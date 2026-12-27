#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickTextDocument>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QTextBlock>
#include <QTextDocument>
#include <QTextLayout>
#include <QtTest>

#include "backend.h"
#include "mapcard.h"
#include "post.h"
#include "posthighlighter.h"
#include "theme.h"
#include "translator.h"

namespace {

bool write(const QString &path, const QByteArray &contents) {
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(contents) == contents.size();
}

int lines(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll().count('\n') : 0;
}

// The window's item with this objectName. What a Repeater, ListView or Loader
// makes isn't a QObject child of the window, so findChild never finds it; walk
// the items instead. Popups aren't items: find those with findChild.
QQuickItem *item(QQuickItem *from, const QString &name) {
    for (auto *child : from->childItems()) {
        if (child->objectName() == name)
            return child;
        if (auto *found = item(child, name))
            return found;
    }
    return nullptr;
}

// A hyprctl that answers with response.json beside it and counts its calls.
QString fakeHyprctl(const QString &directory) {
    const QString command = directory + "/hyprctl";
    write(command, "#!/bin/bash\necho >> '" + directory.toUtf8() + "/calls'\ncat '" + directory.toUtf8()
                       + "/response.json'\n");
    QFile::setPermissions(command, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return command;
}

QJsonObject readCatalog(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()).object() : QJsonObject();
}

// The placeholders in a text, sorted: %1 to %99, and the count (%n, %Ln).
QStringList placeholders(const QString &text) {
    static const QRegularExpression placeholder("%L?(?:[1-9][0-9]?|n)");
    QStringList found;
    for (auto it = placeholder.globalMatch(text); it.hasNext();)
        found << it.next().captured();
    found.sort();
    return found;
}

// Every text the sources hand to qsTr() or tr(), and whether a call passes it
// a count. It walks the code a token at a time, so a string never hides a
// comment or the other way round, C++'s adjacent literals join, and QML's
// single quotes count. A text that isn't a literal can't be in a catalog.
QMap<QString, bool> translatables(const QString &folder, QStringList *problems) {
    QMap<QString, bool> found;
    for (const QFileInfo &info : QDir(folder).entryInfoList({"*.qml", "*.js", "*.cpp", "*.h"}, QDir::Files)) {
        QFile file(info.filePath());
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QString code = QString::fromUtf8(file.readAll());
        qsizetype i = 0;
        auto literal = [&](QString *text) {
            const QChar quote = code[i++];
            for (; i < code.size() && code[i] != quote; ++i) {
                if (code[i] == '\\' && i + 1 < code.size()) {
                    const QChar escaped = code[++i];
                    const int digits = escaped == 'u' ? 4 : escaped == 'x' ? 2 : 0;
                    bool hex = false;
                    const ushort unit = code.mid(i + 1, digits).toUShort(&hex, 16);
                    if (digits && hex) {
                        *text += QChar(unit);
                        i += digits;
                    } else {
                        *text += escaped == 'n' ? QChar('\n') : escaped == 't' ? QChar('\t') : escaped;
                    }
                } else {
                    *text += code[i];
                }
            }
            ++i;
        };
        auto skipSpace = [&] {
            while (i < code.size() && code[i].isSpace())
                ++i;
        };
        while (i < code.size()) {
            const QChar c = code[i];
            if (code.mid(i, 2) == "//") {
                i = code.indexOf('\n', i);
                if (i < 0)
                    break;
            } else if (code.mid(i, 2) == "/*") {
                i = code.indexOf("*/", i + 2);
                if (i < 0)
                    break;
                i += 2;
            } else if (c == '"' || c == '\'') {
                QString skipped;
                literal(&skipped);
            } else if (c.isLetter() || c == '_') {
                const qsizetype start = i;
                while (i < code.size() && (code[i].isLetterOrNumber() || code[i] == '_'))
                    ++i;
                const QString word = code.mid(start, i - start);
                skipSpace();
                if ((word != "qsTr" && word != "tr") || i >= code.size() || code[i] != '(')
                    continue;
                ++i;
                skipSpace();
                if (i >= code.size() || (code[i] != '"' && code[i] != '\'')) {
                    *problems << info.fileName() + ": not a literal: " + code.mid(start, 40);
                    continue;
                }
                QString text;
                do {
                    literal(&text);
                    skipSpace();
                } while (i < code.size() && code[i] == '"');
                // The arguments after the text, to the call's closing parenthesis.
                int depth = 0, commas = 0;
                while (i < code.size()) {
                    const QChar d = code[i];
                    if (d == '"' || d == '\'') {
                        QString skipped;
                        literal(&skipped);
                        continue;
                    }
                    if (d == '(' || d == '[' || d == '{')
                        ++depth;
                    else if ((d == ')' || d == ']' || d == '}') && depth-- == 0)
                        break;
                    else if (d == ',' && depth == 0)
                        ++commas;
                    ++i;
                }
                found[text] = found.value(text) || commas >= 2;
            } else {
                ++i;
            }
        }
    }
    return found;
}

// A backend on made-up data, with its files in a temp directory.
Backend::Setup fakeSetup(const QTemporaryDir &dir) {
    return {QFINDTESTDATA("fake-gh"), dir.filePath("claude"), dir.filePath("data"), dir.filePath("cache"), false};
}

bool script(const QString &path, const QByteArray &body) {
    return write(path, "#!/bin/bash\n" + body)
           && QFile::setPermissions(path, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
}

Activity made(const QString &kind, const QString &repo, const QString &title, bool isPrivate = false) {
    Activity item;
    item.kind = kind;
    item.repo = "ada/" + repo;
    item.repoUrl = "https://github.com/ada/" + repo;
    item.url = item.repoUrl + "/x";
    item.title = title;
    item.isPrivate = isPrivate;
    item.selected = true;
    return item;
}

} // namespace

class GitweetTests : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() { QQuickStyle::setStyle("Material"); MapCard::registerType(); PostHighlighter::registerType(); }

    void lengthCountsLikeX() {
        QCOMPARE(Post::length("hello"), 5);
        QCOMPARE(Post::length("see https://github.com/ada/a-very-long-repository-name-indeed ok"), 4 + 23 + 3);
        QCOMPARE(Post::length("https://a.io https://b.io"), 47);
        QCOMPARE(Post::length(QString::fromUtf8("日本")), 4);
        QCOMPARE(Post::length(QString::fromUtf8("🚀")), 2);
        QCOMPARE(Post::length(QString::fromUtf8("👩‍👩‍👧")), 2);
    }

    void whatDoesNotFitIsFound() {
        QCOMPARE(Post::fitting("hello", 5), 5);
        QCOMPARE(Post::fitting("hello", 4), 4);
        QCOMPARE(Post::fitting("hello", -3), 0);
        // A link and an emoji fit whole or not at all.
        QCOMPARE(Post::fitting("see https://github.com/ada/tidepool", 27), 35);
        QCOMPARE(Post::fitting("see https://github.com/ada/tidepool", 26), 4);
        QCOMPARE(Post::fitting(QString::fromUtf8("a👩‍👩‍👧"), 2), 1);
    }

    void postsAreColoredLikeOnX() {
        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData("import QtQuick\nimport Gitweet\nTextEdit { id: e; textFormat: TextEdit.PlainText; "
                          "PostHighlighter { target: e.textDocument; link: \"#0000ff\"; excess: \"#ff0000\" } }", {});
        QScopedPointer<QObject> edit(component.create());
        QVERIFY2(edit, qPrintable(component.errorString()));
        QTextDocument *document = edit->property("textDocument").value<QQuickTextDocument *>()->textDocument();
        // The text drawn in a color, or on one, across all lines.
        const auto drawn = [&](const QColor &color, bool behind) {
            QStringList found;
            for (QTextBlock block = document->begin(); block.isValid(); block = block.next())
                for (const auto &range : block.layout()->formats())
                    if ((behind ? range.format.background() : range.format.foreground()) == QBrush(color))
                        found << block.text().mid(range.start, range.length);
            return found.join('|');
        };
        edit->setProperty("text", "#qt with @ada, fixes #12\nme@home https://github.com/ada");
        QCOMPARE(drawn(Qt::blue, false), QString("#qt|@ada|https://github.com/ada"));
        QCOMPARE(drawn(Qt::red, true), QString());

        // Typing on the first line pushes the last one over, and undoing pulls it back.
        edit->setProperty("text", QString(275, 'a') + "\nbcde");
        QCOMPARE(drawn(Qt::red, true), QString());
        QMetaObject::invokeMethod(edit.data(), "insert", Q_ARG(int, 0), Q_ARG(QString, "xy"));
        QCOMPARE(drawn(Qt::red, true), QString("de"));
        QMetaObject::invokeMethod(edit.data(), "undo");
        QCOMPARE(drawn(Qt::red, true), QString());
    }

    void titlesLoseTheirPrefixes() {
        QCOMPARE(Post::cleanTitle("feat(ui): add a map (#12)\n\nBody"), QString("Add a map"));
        QCOMPARE(Post::cleanTitle("Fix it."), QString("Fix it"));
        // Not every colon is a conventional commit.
        QCOMPARE(Post::cleanTitle("Parser: accept tabs"), QString("Parser: accept tabs"));
        QVERIFY(Post::isMinor("chore: bump deps"));
        QVERIFY(Post::isMinor("Merge branch 'main'"));
        QVERIFY(!Post::isMinor("Merged cells keep their border"));
        QVERIFY(!Post::isMinor("Add a map"));
    }

    void draftsFitAndLeadWithTheNews() {
        const QDate today(2026, 5, 10);
        QList<Activity> items{made("commit", "tide", "Draw the moon"), made("release", "tide", "v1.2")};
        const QString text = Post::compose(items, "shipped", today, today, today, true);
        QVERIFY2(text.startsWith("Shipped today in tide:"), qPrintable(text));
        QVERIFY(text.indexOf("v1.2") < text.indexOf("Draw the moon"));
        QVERIFY(text.endsWith("https://github.com/ada/tide"));

        for (int i = 0; i < 200; ++i)
            items << made("commit", "repo-" + QString::number(i % 9), QString("Change number %1 ").arg(i) + QString(80, 'x'));
        for (const char *style : {"shipped", "short", "numbers"}) {
            const QString draft = Post::compose(items, style, today.addDays(-6), today, today, true);
            QVERIFY(!draft.isEmpty());
            QVERIFY2(Post::length(draft) <= Post::Limit, qPrintable(draft));
        }
        QVERIFY(Post::compose({}, "shipped", today, today, today, true).isEmpty());
    }

    void aBusyDayIsNotAllAboutOneProject() {
        const QDate today(2026, 5, 10);
        const QList<Activity> items{made("release", "tibo-track", "Tibo Track 1.2"), made("release", "tibo-track", "Tibo Track 1.1"),
                                    made("commit", "tibo-track", "Flip the clock"), made("commit", "lamp", "Dim slowly"),
                                    made("commit", "lamp", "Glow")};
        const QString text = Post::compose(items, "shipped", today, today, today, true);
        QVERIFY2(text.contains("Tibo Track 1.2 is out") && !text.contains("tibo-track Tibo"), qPrintable(text));
        QVERIFY(!text.contains("1.1"));
        QVERIFY(text.indexOf("Dim slowly") < text.indexOf("Flip the clock"));
        // The link is to what the post leads with.
        QVERIFY(text.endsWith("https://github.com/ada/tibo-track"));
    }

    void draftsNeverLinkToAPrivateRepository() {
        const QDate today(2026, 5, 10);
        const QList<Activity> items{made("commit", "secret", "Sketch it", true)};
        for (const char *style : {"shipped", "short", "numbers"})
            QVERIFY(!Post::compose(items, style, today, today, today, true).contains("http"));
    }

    void backendReadsTheYearAndTheDay() {
        QTemporaryDir dir;
        Backend backend(fakeSetup(dir));
        QVERIFY(backend.days().isEmpty());
        backend.refresh();
        QTRY_VERIFY(backend.activity()->count() > 0);
        QCOMPARE(backend.login(), QString("ada-example"));
        QCOMPARE(backend.to(), backend.days().size() - 1);
        QCOMPARE(backend.from(), backend.to());
        QVERIFY(backend.streak() >= 12);

        backend.selectLast(7);
        QTRY_VERIFY(!backend.activityLoading());
        QStringList kinds, minor;
        for (const Activity &item : backend.activity()->items()) {
            kinds << item.kind;
            if (!item.selected)
                minor << item.title;
        }
        QCOMPARE(kinds.count("release"), 1);
        QCOMPARE(kinds.count("merged"), 1);
        QCOMPARE(minor.size(), 2);

        // The next start shows the map before GitHub has answered.
        Backend again(fakeSetup(dir));
        QCOMPARE(again.total(), backend.total());
    }

    void privateWorkIsNeitherAskedForNorTicked() {
        QTemporaryDir dir;
        qputenv("FAKE_GH_LOG", dir.filePath("log").toUtf8());
        Backend backend(fakeSetup(dir));
        backend.refresh();
        QTRY_VERIFY(backend.activity()->count() > 0);
        QFile log(dir.filePath("log"));
        QVERIFY(log.open(QIODevice::ReadOnly));
        QVERIFY(log.readAll().contains("is:public"));
        qunsetenv("FAKE_GH_LOG");
        for (const Activity &item : backend.activity()->items())
            QVERIFY(!item.isPrivate);

        backend.setShowPrivate(true);
        QTRY_VERIFY(!backend.activityLoading());
        int found = 0;
        for (const Activity &item : backend.activity()->items()) {
            found += item.isPrivate;
            QVERIFY(!(item.isPrivate && item.selected));
        }
        QCOMPARE(found, 1);
    }

    void aDraftAskedForEarlyWaitsForGitHub() {
        QTemporaryDir dir;
        Backend backend(fakeSetup(dir));
        QSignalSpy suggested(&backend, &Backend::suggested);
        backend.refresh();
        backend.write();
        QCOMPARE(suggested.count(), 0);
        QTRY_COMPARE(suggested.count(), 1);
        QVERIFY(backend.error().isEmpty());
    }

    void failuresAreExplained() {
        QTemporaryDir dir;
        Backend::Setup setup = fakeSetup(dir);
        qputenv("FAKE_GH_FAIL", "To get started with GitHub CLI, please run:  gh auth login");
        Backend signedOut(setup);
        signedOut.refresh();
        QTRY_VERIFY(signedOut.error().contains("gh auth login"));
        QVERIFY(!signedOut.loading());
        qunsetenv("FAKE_GH_FAIL");

        setup.gh = dir.filePath("missing");
        Backend missing(setup);
        missing.refresh();
        QTRY_VERIFY(missing.error().contains("github-cli"));
    }

    void claudeGetsOnlyWhatIsTicked() {
        QTemporaryDir dir;
        QVERIFY(script(dir.filePath("claude"), "cat > '" + dir.filePath("input").toUtf8()
                                                   + "'\necho 'a warning' >&2\necho 'The tide clock knows the moon now.'\n"));
        Backend backend(fakeSetup(dir));
        QSignalSpy suggested(&backend, &Backend::suggested);
        backend.refresh();
        QTRY_VERIFY(backend.activity()->count() > 1);
        backend.activity()->selectAll(false);
        backend.writeWithClaude();
        QVERIFY(!backend.error().isEmpty());
        backend.activity()->toggle(0);
        const QString ticked = backend.activity()->items()[0].title, other = backend.activity()->items()[1].title;
        backend.writeWithClaude();
        QTRY_COMPARE(suggested.count(), 1);
        QCOMPARE(suggested.first().first().toString(), QString("The tide clock knows the moon now."));
        QFile input(dir.filePath("input"));
        QVERIFY(input.open(QIODevice::ReadOnly));
        const QString sent = input.readAll();
        QVERIFY(sent.contains(ticked));
        QVERIFY(!sent.contains(other));

        QVERIFY(script(dir.filePath("claude"), "echo 'Usage limit reached'\nexit 1\n"));
        backend.writeWithClaude();
        QTRY_VERIFY(backend.error().contains("Usage limit reached"));
        QCOMPARE(suggested.count(), 1);
    }

    void postingOpensXAndKeepsAHistory() {
        QTemporaryDir dir;
        {
            Backend backend(fakeSetup(dir));
            QSignalSpy opened(&backend, &Backend::openRequested);
            backend.post();
            QCOMPARE(opened.count(), 0);
            backend.setDraft("C++ & tides\n#1");
            backend.post();
            QCOMPARE(opened.count(), 1);
            QCOMPARE(opened.first().first().toUrl().toString(QUrl::FullyEncoded),
                     QString("https://x.com/intent/post?text=C%2B%2B%20%26%20tides%0A%231"));
            backend.setDraft("Next one");
        }
        Backend again(fakeSetup(dir));
        QCOMPARE(again.draft(), QString("Next one"));
        QCOMPARE(again.history().size(), 1);
        again.forget(0);
        QVERIFY(again.history().isEmpty());
    }

    void aDraftKnowsWhichDaysItIsAbout() {
        QTemporaryDir dir;
        QVERIFY(script(dir.filePath("claude"), "sleep 0.5\necho 'From Claude.'\n"));
        {
            Backend backend(fakeSetup(dir));
            // As the editor does it: emptied, then filled.
            connect(&backend, &Backend::suggested, &backend, [&](const QString &text) {
                backend.setDraft("");
                backend.setDraft(text);
            });
            backend.refresh();
            QTRY_VERIFY(backend.activity()->count() > 0);
            backend.setDraft("My own words");
            backend.selectLast(7);
            QVERIFY(!backend.draftOutdated());

            backend.write();
            QTRY_VERIFY(backend.draft().startsWith("Shipped this week"));
            QVERIFY(!backend.draftOutdated());
            backend.setDraft(backend.draft() + " Edited.");
            const QString week = backend.draft();
            backend.selectLast(1);
            QVERIFY(backend.draftOutdated());
            backend.selectLast(7);
            QVERIFY(!backend.draftOutdated());

            // Undo brings back the older draft, and what it was about.
            backend.selectLast(1);
            backend.write();
            QTRY_VERIFY(backend.draft().startsWith("Shipped today"));
            QVERIFY(!backend.draftOutdated());
            backend.setDraft("");
            backend.setDraft(week);
            QVERIFY(backend.draftOutdated());
            backend.keepDraft();
            QVERIFY(!backend.draftOutdated());

            // Days picked while Claude writes aren't the ones it was asked about.
            QTRY_VERIFY(!backend.activityLoading());
            backend.writeWithClaude();
            QVERIFY(backend.writing());
            backend.selectLast(7);
            QTRY_COMPARE(backend.draft(), QString("From Claude."));
            QVERIFY(backend.draftOutdated());
        }
        // The next start selects today, which is what this one is about.
        Backend again(fakeSetup(dir));
        QVERIFY(!again.draftOutdated());
        again.selectLast(7);
        QVERIFY(again.draftOutdated());
    }

    void aDamagedFileIsPutAside() {
        QTemporaryDir dir;
        QVERIFY(QDir(dir.path()).mkpath("data"));
        QVERIFY(write(dir.filePath("data/gitweet.json"), "{ my posts"));
        { Backend(fakeSetup(dir)).setDraft("New"); }
        const QStringList kept = QDir(dir.filePath("data")).entryList({"*.unreadable-*"});
        QCOMPARE(kept.size(), 1);
        QFile file(dir.filePath("data/" + kept.first()));
        QVERIFY(file.open(QIODevice::ReadOnly));
        QCOMPARE(file.readAll(), QByteArray("{ my posts"));
    }

    void pictureIsSavedWithoutReplacingAnother() {
        QTemporaryDir dir;
        Backend backend(fakeSetup(dir));
        backend.refresh();
        QTRY_VERIFY(!backend.days().isEmpty());
        MapCard card;
        card.setProperty("days", backend.days());
        card.setProperty("from", backend.from());
        card.setProperty("to", backend.to());
        const QString first = card.save(dir.filePath("pictures")), second = card.save(dir.filePath("pictures"));
        QVERIFY(!first.isEmpty() && !second.isEmpty() && first != second);
        QCOMPARE(QImage(first).size(), QSize(1200, 675));
    }

    void themeFallsBack() {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QColor("black"));
        QVERIFY(!theme.light());
        QCOMPARE(theme.radius(), 0);
    }

    void themeReadsThePalette() {
        QTemporaryDir dir;
        QVERIFY(QDir(dir.path()).mkpath("theme"));
        QVERIFY(write(dir.path() + "/theme/colors.toml", "mode = \"light\"\n"
                                                         "theme_type = \"dark\"\n"
                                                         "accent = \"#112233\"\n"
                                                         "bg = #fafafa # paper\n"
                                                         "foreground = '#202020'\n"
                                                         "color1 = \"#aa0000\"\n"));

        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#112233"));
        QCOMPARE(theme.accentForeground(), QColor("white"));
        QCOMPARE(theme.background(), QColor("#fafafa"));
        QCOMPARE(theme.foreground(), QColor("#202020"));
        QCOMPARE(theme.colors().value("red").value<QColor>(), QColor("#aa0000"));
        QVERIFY(theme.light());
    }

    void themeAsksHyprlandAgainOnlyWhenItReloads() {
        // The fake Hyprland lives outside the theme directory, whose changes
        // the Theme also follows.
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));

        // Once on start, and once more when the event socket connects.
        Theme theme(dir.path(), nullptr, command, events.fullServerName());
        QTRY_VERIFY(events.hasPendingConnections());
        QLocalSocket *hyprland = events.nextPendingConnection();
        QTRY_COMPARE(lines(hypr.filePath("calls")), 2);
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":10}"));
        QTest::qWait(300);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        // Events arrive in pieces; only a whole configreloaded line counts.
        hyprland->write("activewindow>>kitty,~\nconfigrel");
        hyprland->flush();
        QTest::qWait(100);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        hyprland->write("oaded>>\n");
        QTRY_COMPARE(theme.radius(), 10);
        QCOMPARE(lines(hypr.filePath("calls")), 3);
    }

    void themeReachesHyprlandOnceItListens() {
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        Theme theme(dir.path(), nullptr, command, hypr.filePath("events.sock"));
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":8}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));
        QTRY_VERIFY_WITH_TIMEOUT(events.hasPendingConnections(), 5000);
        QTRY_COMPARE(theme.radius(), 8);
    }

    void translatorFallsBackToEnglish() {
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Save").isNull());
    }

    void translatorFollowsTheLanguageFile() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "pt-BR\n"));
        QVERIFY(write(dir.path() + "/pt.json", R"({"Save": "Guardar", "Open": "Abrir"})"));
        QVERIFY(write(dir.path() + "/pt-BR.json", R"({"Save": "Salvar"})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("pt-BR"));
        QCOMPARE(translator.translate("Main", "Save"), QString("Salvar"));
        QCOMPARE(translator.translate("Main", "Open"), QString("Abrir"));
        QVERIFY(translator.translate("Main", "Quit").isNull());
    }

    void translatorSeesAFirstPick() {
        // Before the first pick there is no ~/.config/omarchy to watch.
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/da.json", R"({"Save": "Gem"})"));
        Translator translator(dir.path() + "/omarchy/language", dir.path());
        QVERIFY(QDir(dir.path()).mkpath("omarchy"));
        QVERIFY(write(dir.path() + "/omarchy/language", "da\n"));
        QTRY_COMPARE(translator.translate("Main", "Save"), QString("Gem"));
    }

    void translatorPicksPluralForms() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "ru\n"));
        QVERIFY(write(dir.path() + "/en.json", R"({"%n clips": {"one": "%n clip", "other": "%n clips"},
                                                   "%n files": {"one": "%n file", "other": "%n files"}})"));
        QVERIFY(write(dir.path() + "/ru.json", R"({"%n clips": {"one": "%n клип", "few": "%n клипа", "many": "%n клипов", "other": "%n клипа"}})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 21), QString("%n клип"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 22), QString("%n клипа"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 25), QString("%n клипов"));
        // An untranslated counted string falls back to English, with English rules.
        QCOMPARE(translator.translate("Main", "%n files", nullptr, 21), QString("%n files"));
    }

    void englishCatalogListsEveryString() {
        // en.json is what translators work from: every text the sources
        // translate is in it, as itself or, when counted, as its English
        // plural forms, and nothing else is.
        const QString sources = QFileInfo(QFINDTESTDATA("../src/Main.qml")).absolutePath();
        QStringList problems;
        const QMap<QString, bool> used = translatables(sources, &problems);
        const QJsonObject english = readCatalog(sources + "/i18n/en.json");
        for (auto it = used.begin(); it != used.end(); ++it) {
            const QJsonValue value = english.value(it.key());
            if (value.isUndefined())
                problems << "missing from en.json: " + it.key();
            else if (it.value() && (value.toObject().keys() != QStringList{"one", "other"}
                                    || value.toObject().value("other").toString() != it.key()))
                problems << "counted, so needs its one and other forms: " + it.key();
            else if (!it.value() && value.toString() != it.key())
                problems << "should be itself: " + it.key();
        }
        for (const QString &key : english.keys())
            if (!used.contains(key))
                problems << "in en.json but no source translates it: " + key;
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void catalogsMatchTheEnglishOne() {
        // A catalog may lack a string (it shows in English meanwhile), but what
        // it has translates something in en.json, with the same placeholders,
        // and a counted string has every form its language uses.
        const QString folder = QFileInfo(QFINDTESTDATA("../src/i18n/en.json")).absolutePath();
        const QJsonObject english = readCatalog(folder + "/en.json");
        QStringList problems;
        for (const QFileInfo &file : QDir(folder).entryInfoList({"*.json"}, QDir::Files)) {
            const QString code = file.completeBaseName();
            const QJsonObject catalog = readCatalog(file.filePath());
            if (catalog.isEmpty())
                problems << code + ": not a JSON object, or empty";
            // Some languages reach a form only at a million ("many" in French).
            QSet<QString> categories{"other", Translator::pluralCategory(code, 1000000)};
            for (long long n = 0; n <= 1000; ++n)
                categories << Translator::pluralCategory(code, n);
            for (auto it = catalog.begin(); it != catalog.end(); ++it) {
                const QString where = code + ": " + it.key() + ": ";
                const QJsonValue source = english.value(it.key());
                if (source.isUndefined()) {
                    problems << where + "not in en.json";
                } else if (source.isString()) {
                    if (!it.value().isString() || it.value().toString().isEmpty())
                        problems << where + "needs a translation";
                    else if (placeholders(it.value().toString()) != placeholders(it.key()))
                        problems << where + "has other placeholders than the English";
                } else {
                    const QJsonObject forms = it.value().toObject();
                    const QStringList wanted = placeholders(source.toObject().value("other").toString());
                    for (const QString &category : categories)
                        if (forms.value(category).toString().isEmpty())
                            problems << where + "needs its " + category + " form";
                    // A form other than "other" may say its number in words.
                    for (auto form = forms.begin(); form != forms.end(); ++form) {
                        const QStringList has = placeholders(form.value().toString());
                        QStringList needed = wanted;
                        if (form.key() != "other")
                            needed.removeIf([&](const QString &p) { return p.endsWith('n') && !has.contains(p); });
                        if (has != needed)
                            problems << where + form.key() + " has other placeholders than the English";
                    }
                }
            }
        }
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void windowLoadsAndAnswersTheKeyboard() {
        // A temp language and theme, so the test never depends on the desktop's.
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        const Backend::Setup setup = fakeSetup(dir);
        QDir().mkpath(setup.dataDirectory);
        QVERIFY(write(setup.dataDirectory + "/gitweet.json", "{\"draft\": \"From last time\"}"));
        Backend backend(setup);
        QSignalSpy opened(&backend, &Backend::openRequested);

        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError> &errors) {
            for (const auto &error : errors)
                warnings << error.toString();
        });
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));

        // The draft from last time is still there.
        QCOMPARE(backend.draft(), QString("From last time"));
        QCOMPARE(item(window->contentItem(), "editor")->property("text").toString(), backend.draft());

        // The window asks GitHub by itself, and Space writes the first draft.
        QTRY_VERIFY(backend.activity()->count() > 0);
        QTest::keyClick(window, Qt::Key_Space);
        auto *editor = item(window->contentItem(), "editor");
        QVERIFY(editor);
        const QString draft = editor->property("text").toString();
        QVERIFY2(draft.startsWith("Shipped today in tidepool:"), qPrintable(draft));
        QCOMPARE(backend.draft(), draft);

        // Another style replaces it, and undo brings it back.
        QTest::keyClick(window, Qt::Key_S);
        QVERIFY(editor->property("text").toString().startsWith("New in tidepool:"));
        QTest::keyClick(window, Qt::Key_Z, Qt::ControlModifier);
        QTest::keyClick(window, Qt::Key_Z, Qt::ControlModifier);
        QCOMPARE(backend.draft(), draft);

        // While typing, the single keys are letters.
        QTest::keyClick(window, Qt::Key_E);
        QVERIFY(editor->hasActiveFocus());
        QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
        for (const char key : {'q', ' ', 'p', '1', '?'})
            QTest::keyClick(window, key);
        QCOMPARE(backend.draft(), QString("q p1?"));
        QVERIFY(!backend.showPrivate());

        QGuiApplication::clipboard()->clear();
        QTest::keyClick(window, Qt::Key_Return, Qt::ControlModifier);
        QCOMPARE(opened.count(), 1);
        QCOMPARE(QGuiApplication::clipboard()->image().size(), QSize(1200, 675));
        QCOMPARE(backend.draft(), QString("q p1?"));
        QTest::keyClick(window, Qt::Key_Escape);
        QVERIFY(!editor->hasActiveFocus());

        // The map: keys move the day, a drag selects several.
        const int last = backend.days().size() - 1;
        QTest::keyClick(window, Qt::Key_Left);
        QCOMPARE(backend.to(), last - 7);
        QTest::keyClick(window, Qt::Key_Up, Qt::ShiftModifier);
        QTest::keyClick(window, Qt::Key_Up, Qt::ShiftModifier);
        QCOMPARE(backend.from(), last - 9);
        QCOMPARE(backend.to(), last - 7);
        auto *map = item(window->contentItem(), "map");
        const auto square = [&](int index) {
            const QVariantMap day = backend.days()[index].toMap();
            const double pitch = map->property("pitch").toDouble();
            return map->mapToScene(QPointF(map->property("startX").toDouble() + (day["week"].toInt() + 0.4) * pitch,
                                           22 + (day["weekday"].toInt() + 0.4) * pitch)).toPoint();
        };
        QTest::mousePress(window, Qt::LeftButton, {}, square(100));
        QTest::mouseMove(window, square(104));
        QTest::mouseMove(window, square(110));
        QTest::mouseRelease(window, Qt::LeftButton, {}, square(110));
        QCOMPARE(backend.from(), 100);
        QCOMPARE(backend.to(), 110);

        // The caption reads on the button: the window's own color on its text color.
        auto *button = item(window->contentItem(), "postButton");
        QVERIFY(button);
        QCOMPARE(button->property("contentItem").value<QQuickItem *>()->property("color").value<QColor>(),
                 theme.background());

        // Other days than the draft's: the window says so, and writes a new one when asked.
        QTest::keyClick(window, Qt::Key_1);
        QTRY_VERIFY(!backend.activityLoading());
        QTest::keyClick(window, Qt::Key_Space);
        auto *outdated = item(window->contentItem(), "outdated");
        QVERIFY(outdated && !outdated->isVisible());
        QTest::keyClick(window, Qt::Key_2);
        QVERIFY(outdated->isVisible());
        QTRY_VERIFY(!backend.activityLoading());

        // Beside another window everything still fits, also after having been wide.
        auto *composer = item(window->contentItem(), "composer");
        auto *card = item(window->contentItem(), "card");
        auto *redraft = item(window->contentItem(), "redraft");
        for (const int width : {1500, 900, 749, 720}) {
            window->resize(width, 814);
            QTRY_COMPARE(window->contentItem()->width(), width);
            for (QQuickItem *part : {button, item(window->contentItem(), "mapButton"), card, redraft, editor}) {
                const auto right = [&] { return part->mapToItem(composer, QPointF(part->width(), 0)).x(); };
                QTRY_VERIFY2(right() <= composer->width(),
                             qPrintable(QString("%1 at %2: %3").arg(part->objectName()).arg(width).arg(right())));
            }
        }
        QTest::mouseClick(window, Qt::LeftButton, {}, redraft->mapToScene(QPointF(10, 10)).toPoint());
        QTRY_VERIFY2(backend.draft().startsWith("Tidepool 1.2 is out"), qPrintable(backend.draft()));
        QVERIFY(!outdated->isVisible());

        // The picture's own button takes it off, and the one under the post puts it back.
        const auto click = [&](QQuickItem *part) {
            QTest::mouseClick(window, Qt::LeftButton, {}, part->mapToScene(QPointF(part->width() / 2, part->height() / 2)).toPoint());
        };
        click(item(window->contentItem(), "removeCard"));
        QVERIFY(!backend.attachMap() && !card->isVisible());
        click(item(window->contentItem(), "mapButton"));
        QVERIFY(backend.attachMap() && card->isVisible());

        // A click below the text starts writing, and the end of a long post stays in sight.
        backend.setAttachMap(false);
        auto *page = item(window->contentItem(), "page");
        QTest::mouseClick(window, Qt::LeftButton, {}, page->mapToScene(QPointF(20, page->height() - 6)).toPoint());
        QVERIFY(editor->hasActiveFocus());
        for (int i = 0; i < 40; ++i)
            QTest::keyClick(window, Qt::Key_Return);
        QTRY_VERIFY(page->property("contentY").toDouble() > 0);
        QTest::keyClick(window, Qt::Key_Escape);

        // The style menu: single keys wait while it is open.
        auto *styles = window->findChild<QObject *>("styles");
        QVERIFY(styles);
        click(item(window->contentItem(), "stylePill"));
        QTRY_VERIFY(styles->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_P);
        QVERIFY(!backend.showPrivate());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!styles->property("visible").toBool());

        auto *history = window->findChild<QObject *>("historyPopup");
        QTest::keyClick(window, Qt::Key_H);
        QTRY_VERIFY(history->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!history->property("visible").toBool());

        auto *help = window->findChild<QObject *>("help");
        QTest::keyClick(window, '?');
        QTRY_VERIFY(help->property("opened").toBool());
        // A Material popup animates out: `opened` drops at once, `visible` after.
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!help->property("visible").toBool());

        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }
};

QTEST_MAIN(GitweetTests)
#include "gitweet_tests.moc"

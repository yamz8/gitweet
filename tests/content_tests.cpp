#include <QClipboard>
#include <QGuiApplication>
#include <QTemporaryDir>
#include <QTextDocument>
#include <QtTest>

#include "activitymodel.h"
#include "mapcard.h"
#include "post.h"
#include "posthighlighter.h"

namespace {

Activity commit(const QString &repo, const QString &id, bool isPrivate = false) {
    Activity item;
    item.id = id;
    item.repo = "ada/" + repo;
    item.repoUrl = "https://github.com/" + item.repo;
    item.kind = "commit";
    item.title = "Make it work offline";
    item.isPrivate = isPrivate;
    item.selected = !isPrivate;
    return item;
}

} // namespace

class ContentTests : public QObject {
    Q_OBJECT

private slots:
    void generatedDraftReservesTheLink() {
        const QDate date(2026, 6, 1);
        Activity item = commit(QString(100, 'a'), "one");
        item.title = QString(130, QChar(0x672c));
        for (const auto *style : {"shipped", "short", "numbers"}) {
            const QString text = Post::compose({item}, style, date, date, date, true);
            QVERIFY(text.endsWith("\n\n" + item.repoUrl));
            QVERIFY(Post::length(text) <= Post::Limit);
            if (QString(style) == "short")
                QVERIFY(text.contains("…"));
        }
    }

    void truncationKeepsLinksAndGraphemesIntact() {
        const QString family = QString::fromUtf8("👨‍👩‍👧");
        QCOMPARE(Post::bounded("a" + family + "abc", 5), "a" + family + "…");
        QCOMPARE(Post::bounded("a" + family + "abc", 4), QString("a…"));
        QCOMPARE(Post::bounded("a", 1), QString("a"));
        QVERIFY(Post::bounded("abc", 1).isEmpty());
        const QString url = "https://example.org/story_(part_1)";
        QCOMPARE(Post::length("(" + url + ")."), 26);
        QCOMPARE(Post::length("see " + url + "?a=1&b=2!"), 28);
        QCOMPARE(Post::bounded("see " + url, 26), QString("see…"));
        QCOMPARE(Post::bounded(url + " and more", 25), url + "…");
        QCOMPARE(Post::length(url + "…"), 25);
        QCOMPARE(Post::length("ada@example.org"), 15);
        QVERIFY(Post::length(Post::bounded("foo.development", 9)) <= 9);
    }

    void privateLeadDoesNotPickAnotherProjectsLink() {
        const QDate date(2026, 6, 1);
        auto lead = commit("private", "one", true);
        lead.kind = "release";
        lead.title = "v1";
        const auto other = commit("public", "two");
        for (const auto *style : {"shipped", "short", "numbers"}) {
            const QString text = Post::compose({other, lead}, style, date, date, date, true);
            QVERIFY(!text.contains("https://"));
        }
    }

    void replacingADraftIsOneEdit() {
        QTextDocument document("Previous\npost");
        PostHighlighter highlighter;
        highlighter.setDocument(&document);
        highlighter.replaceText("Another\npost");
        QCOMPARE(document.toPlainText(), QString("Another\npost"));
        document.undo();
        QCOMPARE(document.toPlainText(), QString("Previous\npost"));
        document.redo();
        QCOMPARE(document.toPlainText(), QString("Another\npost"));
        highlighter.replaceText("");
        QVERIFY(document.isEmpty());
    }

    void explicitChoicesSurviveRefreshAndRangeChanges() {
        ActivityModel model;
        const auto first = commit("app", "one"), other = commit("app", "two"), fork = commit("fork", "one");
        model.setItems({first, other});
        model.toggle(0);
        QCOMPARE(model.selectedCount(), 1);
        QCOMPARE(model.repoCounts().value("ada/app").toMap().value("selected").toInt(), 1);
        model.setItems({});
        model.setItems({other, first, fork});
        QCOMPARE(model.selectedCount(), 2);
        QCOMPARE(model.selected().first().id, QString("two"));
        QCOMPARE(model.selected().last().repo, QString("ada/fork"));
        model.toggleRepo("ada/app");
        QCOMPARE(model.selectedCount(), 3);
        model.toggleRepo("ada/app");
        model.setItems({first, other, fork});
        QCOMPARE(model.selectedCount(), 1);
        model.clearOverrides();
        model.setItems({first, other, fork});
        QCOMPARE(model.selectedCount(), 3);
    }

    void privateChoicesRequireExplicitOptIn() {
        ActivityModel model;
        const auto visible = commit("app", "one");
        const auto hidden = commit("app", "one", true);
        const auto second = commit("library", "two");
        model.setItems({visible});
        model.selectAll(true);
        model.setItems({hidden, second});
        QCOMPARE(model.publicCount(), 1);
        QCOMPARE(model.selectedPrivateCount(), 0);
        model.selectAll(false);
        model.selectAll(true);
        QCOMPARE(model.selectedCount(), 1);
        QCOMPARE(model.selectedPrivateCount(), 0);
        model.toggle(0);
        model.setItems({hidden, second});
        QCOMPARE(model.selectedPrivateCount(), 1);
        model.forgetPrivateChoices();
        QCOMPARE(model.selectedPrivateCount(), 0);
        model.setItems({hidden, second});
        QCOMPARE(model.selectedPrivateCount(), 0);
        model.toggleRepo(hidden.repo);
        QCOMPARE(model.selectedPrivateCount(), 1);
        model.selectAll(false);
        QCOMPARE(model.selectedCount(), 0);
    }

    void noMapDoesNotReplaceTheClipboardOrCreateAFile() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        MapCard card;
        QGuiApplication::clipboard()->setText("Keep this");
        QVERIFY(!card.copy());
        QVERIFY(card.save(dir.path()).isEmpty());
        const QVariantList days{QVariantMap{{"date", QDate(2026, 6, 1)}, {"week", 0}},
                                QVariantMap{{"date", QDate(2026, 6, 2)}, {"week", 0}}};
        card.setProperty("days", days);
        card.setProperty("from", 1);
        card.setProperty("to", 0);
        QVERIFY(card.image().isNull());
        QVERIFY(!card.copy());
        QVERIFY(card.save(dir.path()).isEmpty());
        QVERIFY(QDir(dir.path()).entryList(QDir::Files).isEmpty());
        QCOMPARE(QGuiApplication::clipboard()->text(), QString("Keep this"));
    }
};

QTEST_MAIN(ContentTests)
#include "content_tests.moc"

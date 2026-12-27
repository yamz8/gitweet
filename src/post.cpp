#include "post.h"

#include <QLocale>
#include <QMap>
#include <QRegularExpression>
#include <QSet>
#include <QStringList>
#include <QTextBoundaryFinder>

#include <algorithm>
#include <functional>

namespace {

QString shortName(const QString &repo) { return repo.section('/', -1); }

// "tibo-track" and "Tibo Track" are the same name.
QString plain(QString text) {
    text.removeIf([](QChar c) { return !c.isLetterOrNumber(); });
    return text.toCaseFolded();
}

QString shorten(const QString &text, int limit) {
    if (text.size() <= limit)
        return text;
    const qsizetype space = text.lastIndexOf(' ', limit - 1);
    return text.left(space > limit / 2 ? space : limit - 1) + QChar(0x2026);
}

QString counted(int count, const QString &one, const QString &many) {
    return QString::number(count) + ' ' + (count == 1 ? one : many);
}

// "today", "this week", "on Dec 20", or "from Dec 1 to Dec 20".
QString when(const QDate &from, const QDate &to, const QDate &today) {
    const QLocale english(QLocale::English, QLocale::UnitedStates);
    if (from == to)
        return to == today ? "today" : "on " + english.toString(to, "MMM d");
    const int days = from.daysTo(to) + 1;
    if (to == today && days == 7)
        return "this week";
    if (to == today)
        return QString("in the last %1 days").arg(days);
    return "from " + english.toString(from, "MMM d") + " to " + english.toString(to, "MMM d");
}

// Hands over each link and character as X counts them, with where it ends and
// what it weighs, until told to stop.
void measure(const QString &text, const std::function<bool(qsizetype end, int weight)> &each) {
    const auto characters = [&](qsizetype from, qsizetype to) {
        const QString part = text.mid(from, to - from);
        QTextBoundaryFinder finder(QTextBoundaryFinder::Grapheme, part);
        qsizetype start = 0;
        for (qsizetype end = finder.toNextBoundary(); end > 0; end = finder.toNextBoundary()) {
            int weight = 0;
            bool emoji = false;
            for (const uint c : part.mid(start, end - start).normalized(QString::NormalizationForm_C).toUcs4()) {
                const bool light = c <= 4351 || (c >= 8192 && c <= 8205) || (c >= 8208 && c <= 8223)
                                   || (c >= 8242 && c <= 8247);
                weight += light ? 1 : 2;
                emoji = emoji || c >= 0x1F000 || c == 0xFE0F || c == 0x20E3;
            }
            // A family or a flag is several characters but counts as one emoji.
            if (!each(from + end, emoji ? 2 : weight))
                return false;
            start = end;
        }
        return true;
    };
    qsizetype done = 0;
    for (auto it = Post::links().globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        if (!characters(done, match.capturedStart()) || !each(match.capturedEnd(), 23))
            return;
        done = match.capturedEnd();
    }
    characters(done, text.size());
}

} // namespace

int Post::score(const Activity &item) {
    if (item.minor)
        return 0;
    static const QMap<QString, int> scores{{"release", 100}, {"repo", 80}, {"merged", 70},
                                           {"pr", 60},       {"commit", 40}, {"issue", 30}};
    return scores.value(item.kind);
}

const QRegularExpression &Post::links() {
    static const QRegularExpression link(
        "https?://[^\\s]+|\\b(?:[a-z0-9-]+\\.)+(?:com|org|net|io|dev|app|ai|co|sh|me|gg|xyz)\\b(?:/[^\\s]*)?",
        QRegularExpression::CaseInsensitiveOption);
    return link;
}

int Post::length(const QString &text) {
    int total = 0;
    measure(text, [&](qsizetype, int weight) {
        total += weight;
        return true;
    });
    return total;
}

qsizetype Post::fitting(const QString &text, int limit) {
    qsizetype fits = 0;
    measure(text, [&](qsizetype end, int weight) {
        limit -= weight;
        if (limit >= 0)
            fits = end;
        return limit >= 0;
    });
    return fits;
}

QString Post::cleanTitle(const QString &message) {
    static const QRegularExpression prefix("^[a-z]+(?:\\([^)]*\\))?!?:\\s+", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression number("\\s*\\(#\\d+\\)\\s*$");
    static const QRegularExpression conventional(
        "^(?:feat|fix|docs|chore|refactor|perf|test|tests|build|ci|style|revert)(?:\\([^)]*\\))?!?:\\s+",
        QRegularExpression::CaseInsensitiveOption);
    QString title = message.section('\n', 0, 0).trimmed();
    title.remove(number);
    if (conventional.match(title).hasMatch())
        title.remove(prefix);
    while (title.endsWith('.'))
        title.chop(1);
    if (!title.isEmpty())
        title[0] = title[0].toUpper();
    return title;
}

bool Post::isMinor(const QString &message) {
    static const QRegularExpression minor(
        "^(?:(?:chore|ci|test|tests|style|build|docs)(?:\\([^)]*\\))?!?:|merge\\b|bump\\b|wip\\b|typo|fixup!|squash!|"
        "update (?:readme|lockfile|changelog)|initial commit)",
        QRegularExpression::CaseInsensitiveOption);
    return minor.match(message.trimmed()).hasMatch();
}

QList<Activity> Post::ranked(const QList<Activity> &items) {
    QList<Activity> sorted = items;
    std::stable_sort(sorted.begin(), sorted.end(), [](const Activity &a, const Activity &b) {
        const int left = score(a), right = score(b);
        return left != right ? left > right : a.at > b.at;
    });
    // A squashed pull request and its commit say the same thing once.
    QSet<QString> seen;
    sorted.removeIf([&](const Activity &item) {
        const QString key = item.repo + '\n' + item.title.toCaseFolded();
        if (seen.contains(key))
            return true;
        seen.insert(key);
        return false;
    });
    return sorted;
}

QList<Activity> Post::spread(const QList<Activity> &ranked) {
    QList<Activity> left = ranked, result;
    // Of several releases in the same days, the newest is the news.
    QSet<QString> released;
    left.removeIf([&](const Activity &item) {
        if (item.kind != "release")
            return false;
        const bool again = released.contains(item.repo);
        released.insert(item.repo);
        return again;
    });
    while (!left.isEmpty()) {
        QSet<QString> taken;
        left.removeIf([&](const Activity &item) {
            if (taken.contains(item.repo))
                return false;
            taken.insert(item.repo);
            result << item;
            return true;
        });
    }
    return result;
}

QString Post::compose(const QList<Activity> &items, const QString &style, const QDate &from, const QDate &to,
                      const QDate &today, bool link) {
    const QList<Activity> best = spread(ranked(items));
    if (best.isEmpty())
        return {};

    QSet<QString> repos;
    for (const Activity &item : best)
        repos.insert(item.repo);
    const QString main = best.first().repo;
    const QString time = when(from, to, today);

    // The link goes with what the post leads with. A private repository's address is useless to readers, and says it exists.
    QString footer;
    if (link) {
        const auto target = std::find_if(best.begin(), best.end(), [](const Activity &item) { return !item.isPrivate; });
        if (target != best.end())
            footer = "\n\n" + (best.size() == 1 && target->kind != "commit" ? target->url : target->repoUrl);
    }

    const auto headline = [](const Activity &item, int limit) {
        if (item.kind == "release") {
            // Many releases are already named after their project.
            const QString name = shortName(item.repo);
            const QString title = plain(item.title).contains(plain(name)) ? item.title : name + ' ' + item.title;
            return shorten(title, limit - 7) + " is out";
        }
        if (item.kind == "repo")
            return shorten("Started " + shortName(item.repo)
                               + (item.title == shortName(item.repo) ? QString() : ": " + item.title), limit);
        return shorten(item.title, limit);
    };

    if (style == "short") {
        const Activity &top = best.first();
        QString text = headline(top, 200);
        if (top.kind != "release" && top.kind != "repo")
            text = "New in " + shortName(top.repo) + ": " + text;
        return text + footer;
    }

    if (style == "numbers") {
        int commits = 0, pulls = 0, releases = 0;
        for (const Activity &item : items) {
            commits += item.kind == "commit";
            pulls += item.kind == "pr" || item.kind == "merged";
            releases += item.kind == "release";
        }
        QStringList parts;
        if (commits)
            parts << counted(commits, "commit", "commits");
        if (pulls)
            parts << counted(pulls, "pull request", "pull requests");
        if (releases)
            parts << counted(releases, "release", "releases");
        if (parts.isEmpty())
            parts << counted(items.size(), "update", "updates");
        const QString last = parts.takeLast();
        QString text = (parts.isEmpty() ? last : parts.join(", ") + " and " + last)
                       + (repos.size() == 1 ? " in " + shortName(main) : QString(" across %1 repos").arg(repos.size()))
                       + ' ' + time + '.';
        const QString highlight = "\n\nHighlight: " + headline(best.first(), 110);
        if (length(text + highlight + footer) <= Limit)
            text += highlight;
        return text + footer;
    }

    QString text = "Shipped " + time + (repos.size() == 1 ? " in " + shortName(main) : QString()) + ":\n";
    int shown = 0;
    for (const Activity &item : best) {
        QString line = headline(item, 90);
        if (repos.size() > 1 && item.kind != "release" && item.kind != "repo")
            line = shortName(item.repo) + ": " + line;
        const QString bullet = "\n" + QString(QChar(0x2022)) + ' ' + line;
        // Room stays for the "+ 12 more" that closes a list cut short.
        if (shown == 5 || length(text + bullet + footer) > Limit - 12)
            break;
        text += bullet;
        ++shown;
    }
    if (shown < best.size())
        text += QString("\n+ %1 more").arg(best.size() - shown);
    return text + footer;
}

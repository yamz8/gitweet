#pragma once

#include <QDate>
#include <QDateTime>
#include <QList>
#include <QRegularExpression>
#include <QString>

// One thing done on GitHub, as the list shows it and a post can mention it.
struct Activity {
    QString id;    // A commit's sha, or the web address of anything else.
    QString kind;  // commit, pr, merged, issue, release, or repo
    QString repo;  // owner/name
    QString title; // As a post would say it, without prefixes or numbers.
    QString url;
    QString repoUrl;
    QDateTime at;
    bool isPrivate = false;
    bool minor = false; // Housekeeping nobody posts about: merges, chores, bumps.
    bool selected = false;
};

// Turns work into words, with nothing in here touching the network.
namespace Post {
constexpr int Limit = 280;

// The length X counts: a link is 23 whatever its real length, and emoji and
// CJK characters count double.
int length(const QString &text);

// Where the text stops fitting in a limit, its end when all of it fits.
qsizetype fitting(const QString &text, int limit);

// Shortens generated text at a whole character or link, with room for an ellipsis.
QString bounded(const QString &text, int limit = Limit);

// What X makes a link of.
const QRegularExpression &links();

// "feat(ui): add a map (#12)" becomes "Add a map".
QString cleanTitle(const QString &message);
bool isMinor(const QString &message);

// How much news an item is, 0 for housekeeping.
int score(const Activity &item);

// Best news first: releases, then new projects, pull requests, and commits.
QList<Activity> ranked(const QList<Activity> &items);

// The best of each repository, then the next best of each, so a post about a
// busy day isn't all about one project.
QList<Activity> spread(const QList<Activity> &ranked);

// A post about the items that fits the limit. style is shipped, short, or
// numbers. The post is the user's own document, so it is always English,
// like the commit messages it quotes.
QString compose(const QList<Activity> &items, const QString &style, const QDate &from, const QDate &to,
                const QDate &today, bool link);
}

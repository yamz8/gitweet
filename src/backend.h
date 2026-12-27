#pragma once

#include <QDate>
#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariantList>

#include <functional>

#include "activitymodel.h"

// What the user did on GitHub, read through the gh command they are already
// signed in to, and the post they are writing about it.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString login READ login NOTIFY calendarChanged)
    Q_PROPERTY(QString name READ name NOTIFY calendarChanged)
    Q_PROPERTY(QUrl avatar READ avatar NOTIFY avatarChanged)
    Q_PROPERTY(QVariantList days READ days NOTIFY calendarChanged)
    Q_PROPERTY(int total READ total NOTIFY calendarChanged)
    Q_PROPERTY(int streak READ streak NOTIFY calendarChanged)
    Q_PROPERTY(int longestStreak READ longestStreak NOTIFY calendarChanged)
    Q_PROPERTY(int from READ from NOTIFY selectionChanged)
    Q_PROPERTY(int to READ to NOTIFY selectionChanged)
    Q_PROPERTY(int selectionTotal READ selectionTotal NOTIFY selectionChanged)
    Q_PROPERTY(ActivityModel *activity READ activity CONSTANT)
    Q_PROPERTY(int commitTotal READ commitTotal NOTIFY activityChanged)
    Q_PROPERTY(int commitsShown READ commitsShown NOTIFY activityChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY busyChanged)
    Q_PROPERTY(bool activityLoading READ activityLoading NOTIFY busyChanged)
    Q_PROPERTY(bool writing READ writing NOTIFY busyChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(QString draft READ draft WRITE setDraft NOTIFY draftChanged)
    Q_PROPERTY(int draftLength READ draftLength NOTIFY draftChanged)
    Q_PROPERTY(bool draftOutdated READ draftOutdated NOTIFY draftOutdatedChanged)
    Q_PROPERTY(int limit READ limit CONSTANT)
    Q_PROPERTY(QString style READ style WRITE setStyle NOTIFY settingsChanged)
    Q_PROPERTY(bool showPrivate READ showPrivate WRITE setShowPrivate NOTIFY settingsChanged)
    Q_PROPERTY(bool includeLink READ includeLink WRITE setIncludeLink NOTIFY settingsChanged)
    Q_PROPERTY(bool attachMap READ attachMap WRITE setAttachMap NOTIFY settingsChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)

public:
    // Tests pass fake commands and temp directories; empty means the real ones.
    struct Setup {
        QString gh, claude, dataDirectory, cacheDirectory;
        bool fetchAvatar = true;
    };
    explicit Backend(const Setup &setup, QObject *parent = nullptr);
    ~Backend() override;

    QString login() const { return m_login; }
    QString name() const { return m_name; }
    QUrl avatar() const { return m_avatar; }
    QVariantList days() const { return m_days; }
    int total() const { return m_total; }
    int streak() const { return m_streak; }
    int longestStreak() const { return m_longestStreak; }
    int from() const { return m_from; }
    int to() const { return m_to; }
    int selectionTotal() const;
    ActivityModel *activity() { return &m_activity; }
    int commitTotal() const { return m_commitTotal; }
    int commitsShown() const { return m_commitsShown; }
    bool loading() const { return m_loading; }
    bool activityLoading() const { return m_pending > 0 || m_debounce.isActive(); }
    bool writing() const { return m_writing; }
    QString error() const;
    QString draft() const { return m_draft; }
    void setDraft(const QString &draft);
    int draftLength() const { return Post::length(m_draft); }
    // The draft was written about other days than the ones selected now.
    bool draftOutdated() const;
    int limit() const { return Post::Limit; }
    QString style() const { return m_style; }
    void setStyle(const QString &style);
    bool showPrivate() const { return m_showPrivate; }
    void setShowPrivate(bool show);
    bool includeLink() const { return m_includeLink; }
    void setIncludeLink(bool include);
    bool attachMap() const { return m_attachMap; }
    void setAttachMap(bool attach);
    QVariantList history() const { return m_history.toVariantList(); }

    Q_INVOKABLE void refresh();
    // Reads GitHub again when what is shown is from a while ago.
    Q_INVOKABLE void refreshIfStale();
    Q_INVOKABLE void select(int from, int to);
    Q_INVOKABLE void selectLast(int days);
    Q_INVOKABLE void write();
    Q_INVOKABLE void writeWithClaude();
    // The draft is fine for the days selected now.
    Q_INVOKABLE void keepDraft();
    Q_INVOKABLE void copyDraft();
    // Opens the draft in X's own composer, where the user has the last word.
    Q_INVOKABLE void post();
    Q_INVOKABLE void forget(int index);
    Q_INVOKABLE void dismissError();
    void retranslate() { emit errorChanged(); }
    void reportOpenFailure() { fail(NoBrowser); }

signals:
    void calendarChanged();
    void avatarChanged();
    void selectionChanged();
    void activityChanged();
    void busyChanged();
    void errorChanged();
    void draftChanged();
    void draftOutdatedChanged();
    void settingsChanged();
    void historyChanged();
    // A new draft for the editor, which puts it in as an undoable edit.
    void suggested(const QString &text);
    void openRequested(const QUrl &url);

private:
    enum Problem { None, NoGh, SignedOut, GitHubFailed, NoClaude, ClaudeFailed, NothingTicked, NotSaved, NoBrowser };
    struct Result {
        bool started = false, ok = false;
        QByteArray output;
        QString error;
    };
    struct Fetched {
        QList<Activity> items;
        int commitTotal = 0, commitsShown = 0;
    };
    struct Span {
        QDate from, to;
        bool operator==(const Span &) const = default;
    };
    using Done = std::function<void(const Result &)>;

    void run(const QString &program, const QStringList &arguments, const QByteArray &input, int timeout, const Done &done);
    void fail(Problem problem, const QString &detail = {});
    void failGitHub(const Result &result);
    bool readCalendar(const QByteArray &json);
    void fetchAvatar(const QUrl &url);
    void fetchActivity();
    void fetchCommits(int generation, int page, const QString &query);
    void finishPart(int generation);
    void showActivity(const Fetched &fetched);
    void clearActivity();
    QString activityKey() const;
    QDate dateAt(int index) const;
    Span selection() const { return {dateAt(m_from), dateAt(m_to)}; }
    void suggest(QString text, const Span &about);
    void load();
    void save();
    void saveSoon();

    Setup m_setup;
    QString m_login, m_name;
    QUrl m_avatar;
    QVariantList m_days;
    int m_total = 0, m_streak = 0, m_longestStreak = 0;
    int m_from = -1, m_to = -1;
    ActivityModel m_activity;
    int m_commitTotal = 0, m_commitsShown = 0;
    // An answer for days no longer selected carries an old generation.
    int m_generation = 0, m_pending = 0;
    bool m_partFailed = false;
    // A draft asked for while GitHub is still being read.
    void (Backend::*m_whenRead)() = nullptr;
    Fetched m_fetching;
    QHash<QString, Fetched> m_fetched;
    QDateTime m_refreshedAt;
    bool m_loading = false, m_writing = false, m_avatarFetched = false;
    Problem m_problem = None;
    QString m_problemDetail;
    QString m_draft, m_style = "shipped";
    // The days the draft is about, unknown for one the user wrote alone.
    Span m_draftAbout;
    // The same for drafts since replaced, which undo can bring back.
    QHash<QString, Span> m_draftsAbout;
    bool m_showPrivate = false, m_includeLink = true, m_attachMap = true;
    QJsonArray m_history;
    QTimer m_debounce, m_saveTimer;
};

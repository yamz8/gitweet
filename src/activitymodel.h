#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QVariantMap>

#include "post.h"

// The work in the selected days, grouped by repository, busiest first. A
// model rather than a plain list, so ticking a row doesn't scroll the view.
class ActivityModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY changed)
    Q_PROPERTY(int selectedCount READ selectedCount NOTIFY changed)
    Q_PROPERTY(int selectedPrivateCount READ selectedPrivateCount NOTIFY changed)
    Q_PROPERTY(int publicCount READ publicCount NOTIFY changed)
    Q_PROPERTY(QVariantMap repoCounts READ repoCounts NOTIFY changed)

public:
    enum Role { Kind = Qt::UserRole + 1, Repo, Title, Url, At, Private, Selected };

    using QAbstractListModel::QAbstractListModel;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    void setItems(QList<Activity> items);
    void clearOverrides();
    void forgetPrivateChoices();
    const QList<Activity> &items() const { return m_items; }
    QList<Activity> selected() const;
    int count() const { return m_items.size(); }
    int selectedCount() const { return m_selectedCount; }
    int selectedPrivateCount() const { return m_selectedPrivateCount; }
    int publicCount() const { return m_publicCount; }
    QVariantMap repoCounts() const { return m_repoCounts; }

    Q_INVOKABLE void toggle(int row);
    Q_INVOKABLE void toggleRepo(const QString &repo);
    Q_INVOKABLE void selectAll(bool selected);

signals:
    void changed();

private:
    void choose(Activity &item, bool selected);
    void updateCounts();
    void notifySelection(int first, int last);

    // The same commit can belong to different repositories. A public choice
    // must never silently opt a user into sharing a private version.
    using Choices = QHash<QPair<QString, QString>, bool>;
    Choices m_publicChoices, m_privateChoices;
    QList<Activity> m_items;
    QVariantMap m_repoCounts;
    int m_selectedCount = 0, m_selectedPrivateCount = 0, m_publicCount = 0;
};

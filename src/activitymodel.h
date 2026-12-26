#pragma once

#include <QAbstractListModel>

#include "post.h"

// The work in the selected days, grouped by repository, busiest first. A
// model rather than a plain list, so ticking a row doesn't scroll the view.
class ActivityModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY changed)
    Q_PROPERTY(int selectedCount READ selectedCount NOTIFY changed)

public:
    enum Role { Kind = Qt::UserRole + 1, Repo, Title, Url, At, Private, Selected };

    using QAbstractListModel::QAbstractListModel;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    void setItems(QList<Activity> items);
    const QList<Activity> &items() const { return m_items; }
    QList<Activity> selected() const;
    int count() const { return m_items.size(); }
    int selectedCount() const;

    Q_INVOKABLE void toggle(int row);
    Q_INVOKABLE void toggleRepo(const QString &repo);
    Q_INVOKABLE void selectAll(bool selected);

signals:
    void changed();

private:
    QList<Activity> m_items;
};

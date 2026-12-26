#include "activitymodel.h"

#include <QHash>

#include <algorithm>

int ActivityModel::rowCount(const QModelIndex &parent) const { return parent.isValid() ? 0 : m_items.size(); }

QVariant ActivityModel::data(const QModelIndex &index, int role) const {
    if (index.row() < 0 || index.row() >= m_items.size())
        return {};
    const Activity &item = m_items[index.row()];
    switch (role) {
    case Kind: return item.kind;
    case Repo: return item.repo;
    case Title: return item.title;
    case Url: return item.url;
    case At: return item.at;
    case Private: return item.isPrivate;
    case Selected: return item.selected;
    }
    return {};
}

QHash<int, QByteArray> ActivityModel::roleNames() const {
    return {{Kind, "kind"}, {Repo, "repo"}, {Title, "title"}, {Url, "url"},
            {At, "at"}, {Private, "isPrivate"}, {Selected, "selected"}};
}

void ActivityModel::setItems(QList<Activity> items) {
    QHash<QString, int> counts;
    for (const Activity &item : items)
        ++counts[item.repo];
    std::stable_sort(items.begin(), items.end(), [&](const Activity &a, const Activity &b) {
        if (a.repo != b.repo) {
            const int left = counts.value(a.repo), right = counts.value(b.repo);
            return left != right ? left > right : a.repo < b.repo;
        }
        // The news first, and merges and chores last.
        const int left = Post::score(a), right = Post::score(b);
        return left != right ? left > right : a.at > b.at;
    });
    beginResetModel();
    m_items = items;
    endResetModel();
    emit changed();
}

QList<Activity> ActivityModel::selected() const {
    QList<Activity> found;
    std::copy_if(m_items.begin(), m_items.end(), std::back_inserter(found), [](const Activity &a) { return a.selected; });
    return found;
}

int ActivityModel::selectedCount() const {
    return std::count_if(m_items.begin(), m_items.end(), [](const Activity &a) { return a.selected; });
}

void ActivityModel::toggle(int row) {
    if (row < 0 || row >= m_items.size())
        return;
    m_items[row].selected = !m_items[row].selected;
    emit dataChanged(index(row), index(row), {Selected});
    emit changed();
}

void ActivityModel::toggleRepo(const QString &repo) {
    const bool all = std::all_of(m_items.begin(), m_items.end(),
                                 [&](const Activity &a) { return a.repo != repo || a.selected; });
    for (Activity &item : m_items)
        if (item.repo == repo)
            item.selected = !all;
    emit dataChanged(index(0), index(m_items.size() - 1), {Selected});
    emit changed();
}

void ActivityModel::selectAll(bool selected) {
    if (m_items.isEmpty())
        return;
    for (Activity &item : m_items)
        item.selected = selected;
    emit dataChanged(index(0), index(m_items.size() - 1), {Selected});
    emit changed();
}

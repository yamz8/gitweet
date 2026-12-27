#include "activitymodel.h"

#include <algorithm>
#include <utility>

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
    for (Activity &item : items) {
        ++counts[item.repo];
        const Choices &choices = item.isPrivate ? m_privateChoices : m_publicChoices;
        item.selected = choices.value({item.repo, item.id}, item.selected && !item.isPrivate);
    }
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
    m_items = std::move(items);
    updateCounts();
    endResetModel();
    emit changed();
}

void ActivityModel::clearOverrides() {
    m_publicChoices.clear();
    forgetPrivateChoices();
}

void ActivityModel::forgetPrivateChoices() {
    m_privateChoices.clear();
    if (!m_selectedPrivateCount)
        return;
    for (Activity &item : m_items)
        if (item.isPrivate)
            item.selected = false;
    notifySelection(0, count() - 1);
}

QList<Activity> ActivityModel::selected() const {
    QList<Activity> found;
    std::copy_if(m_items.begin(), m_items.end(), std::back_inserter(found), [](const Activity &a) { return a.selected; });
    return found;
}

void ActivityModel::choose(Activity &item, bool selected) {
    item.selected = selected;
    if (!item.id.isEmpty()) {
        Choices &choices = item.isPrivate ? m_privateChoices : m_publicChoices;
        choices.insert({item.repo, item.id}, selected);
    }
}

void ActivityModel::updateCounts() {
    m_selectedCount = m_selectedPrivateCount = m_publicCount = 0;
    m_repoCounts.clear();
    for (int first = 0; first < count();) {
        const QString &repo = m_items[first].repo;
        int end = first, selected = 0;
        while (end < count() && m_items[end].repo == repo) {
            const Activity &item = m_items[end++];
            selected += item.selected;
            m_publicCount += !item.isPrivate;
            m_selectedPrivateCount += item.isPrivate && item.selected;
        }
        m_selectedCount += selected;
        m_repoCounts.insert(repo, QVariantMap{{"selected", selected}, {"total", end - first}});
        first = end;
    }
}

void ActivityModel::notifySelection(int first, int last) {
    updateCounts();
    emit dataChanged(index(first), index(last), {Selected});
    emit changed();
}

void ActivityModel::toggle(int row) {
    if (row < 0 || row >= m_items.size())
        return;
    choose(m_items[row], !m_items[row].selected);
    notifySelection(row, row);
}

void ActivityModel::toggleRepo(const QString &repo) {
    const QVariantMap counts = m_repoCounts.value(repo).toMap();
    if (counts.isEmpty())
        return;
    const bool check = counts["selected"] != counts["total"];
    for (Activity &item : m_items)
        if (item.repo == repo)
            choose(item, check);
    notifySelection(0, count() - 1);
}

void ActivityModel::selectAll(bool selected) {
    if (m_items.isEmpty())
        return;
    for (Activity &item : m_items)
        choose(item, selected && !item.isPrivate);
    notifySelection(0, count() - 1);
}

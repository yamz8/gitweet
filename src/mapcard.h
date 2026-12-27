#pragma once

#include <QColor>
#include <QDate>
#include <QQuickPaintedItem>
#include <QVariantList>

// The picture that goes with a post: the contribution map with the days the
// post is about picked out. One function paints it, on screen and in the file.
class MapCard : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QVariantList days MEMBER m_days NOTIFY changed)
    Q_PROPERTY(QString login MEMBER m_login NOTIFY changed)
    Q_PROPERTY(int from MEMBER m_from NOTIFY changed)
    Q_PROPERTY(int to MEMBER m_to NOTIFY changed)
    Q_PROPERTY(QColor heat MEMBER m_heat NOTIFY changed)
    Q_PROPERTY(QColor background MEMBER m_background NOTIFY changed)
    Q_PROPERTY(QColor foreground MEMBER m_foreground NOTIFY changed)
    // Rounds the picture on screen only, as X rounds what is attached to a post.
    Q_PROPERTY(qreal corner MEMBER m_corner NOTIFY changed)

public:
    // X shows a wide picture whole at 16:9.
    static constexpr int Width = 1200, Height = 675;

    explicit MapCard(QQuickItem *parent = nullptr);
    void paint(QPainter *painter) override;
    QImage image() const;

    Q_INVOKABLE bool copy() const;
    // Saves into the Pictures folder and returns the path, empty when it failed.
    Q_INVOKABLE QString save(const QString &directory = {}) const;

    static void registerType();

signals:
    void changed();

private:
    bool validSelection() const;
    void draw(QPainter *painter) const;

    QVariantList m_days;
    QString m_login;
    int m_from = -1, m_to = -1;
    qreal m_corner = 0;
    QColor m_heat = Qt::green, m_background = Qt::black, m_foreground = Qt::white;
};

#pragma once

#include <QColor>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>

// Colors a post as X does while it is written: links, hashtags, and names
// stand out, and whatever is past the limit is marked.
class PostHighlighter : public QSyntaxHighlighter {
    Q_OBJECT
    Q_PROPERTY(QQuickTextDocument *target READ target WRITE setTarget NOTIFY changed)
    Q_PROPERTY(QColor link MEMBER m_link NOTIFY changed)
    Q_PROPERTY(QColor excess MEMBER m_excess NOTIFY changed)

public:
    explicit PostHighlighter(QObject *parent = nullptr);
    QQuickTextDocument *target() const { return m_target; }
    void setTarget(QQuickTextDocument *target);
    Q_INVOKABLE void replaceText(const QString &text);
    Q_INVOKABLE void clearUndoHistory();

    static void registerType();

signals:
    void changed();

protected:
    void highlightBlock(const QString &text) override;

private:
    void updateExcess();

    QQuickTextDocument *m_target = nullptr;
    QMetaObject::Connection m_contentsChange;
    int m_excessStart = 0, m_excessEnd = 0;
    QColor m_link = Qt::blue, m_excess = Qt::red;
};

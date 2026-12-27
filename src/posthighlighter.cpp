#include "posthighlighter.h"

#include <QRegularExpression>
#include <QTextBlock>
#include <QTextCursor>
#include <qqml.h>

#include <algorithm>

#include "post.h"

PostHighlighter::PostHighlighter(QObject *parent) : QSyntaxHighlighter(parent) {
    connect(this, &PostHighlighter::changed, this, &QSyntaxHighlighter::rehighlight);
}

void PostHighlighter::registerType() { qmlRegisterType<PostHighlighter>("Gitweet", 1, 0, "PostHighlighter"); }

void PostHighlighter::setTarget(QQuickTextDocument *target) {
    if (target == m_target)
        return;
    disconnect(m_contentsChange);
    m_target = target;
    setDocument(target ? target->textDocument() : nullptr);
    if (document()) {
        m_contentsChange = connect(document(), &QTextDocument::contentsChange, this, &PostHighlighter::updateExcess);
        updateExcess();
    }
    emit changed();
}

void PostHighlighter::replaceText(const QString &text) {
    if (!document())
        return;
    // Undo should restore the previous draft in one step, and autosave
    // should never see an empty document between the two drafts.
    QTextCursor cursor(document());
    cursor.beginEditBlock();
    cursor.select(QTextCursor::Document);
    cursor.insertText(text);
    cursor.endEditBlock();
}

void PostHighlighter::clearUndoHistory() {
    if (document())
        document()->clearUndoRedoStacks();
}

void PostHighlighter::updateExcess() {
    // The handoff trims only the outside of the whole post. Typing on a later
    // line can turn trailing spaces on an earlier line into counted text.
    const QString text = document()->toPlainText();
    const QString sent = text.trimmed();
    const int fit = Post::fitting(sent, Post::Limit);
    int start = 0, end = 0;
    if (fit < sent.size()) {
        const int offset = text.indexOf(sent);
        start = offset + fit;
        end = offset + sent.size();
    }
    if (m_excessStart == start && m_excessEnd == end)
        return;
    m_excessStart = start;
    m_excessEnd = end;
    rehighlight();
}

void PostHighlighter::highlightBlock(const QString &text) {
    static const QRegularExpression tag("(?<![\\w&/])(?:#\\w*[^\\W\\d]\\w*|@\\w{1,15}\\b)",
                                        QRegularExpression::UseUnicodePropertiesOption);
    for (const QRegularExpression &pattern : {Post::links(), tag}) {
        for (auto it = pattern.globalMatch(text); it.hasNext();) {
            const auto match = it.next();
            setFormat(match.capturedStart(), match.capturedLength(), m_link);
        }
    }

    const int position = currentBlock().position();
    const int end = std::min(int(text.size()), m_excessEnd - position);
    for (int i = std::max(0, m_excessStart - position); i < end; ++i) {
        QTextCharFormat marked = format(i);
        marked.setBackground(m_excess);
        setFormat(i, 1, marked);
    }
}

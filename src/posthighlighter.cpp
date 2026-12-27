#include "posthighlighter.h"

#include <QRegularExpression>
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
    m_target = target;
    setDocument(target ? target->textDocument() : nullptr);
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

void PostHighlighter::highlightBlock(const QString &text) {
    // A block's state is the length of the post up to and with it, so an edit
    // carries on to the lines after it for as long as their place changes.
    const int before = std::max(0, previousBlockState());
    setCurrentBlockState(before + Post::length(text) + 1);

    static const QRegularExpression tag("(?<![\\w&/])(?:#\\w*[^\\W\\d]\\w*|@\\w{1,15}\\b)",
                                        QRegularExpression::UseUnicodePropertiesOption);
    for (const QRegularExpression &pattern : {Post::links(), tag}) {
        for (auto it = pattern.globalMatch(text); it.hasNext();) {
            const auto match = it.next();
            setFormat(match.capturedStart(), match.capturedLength(), m_link);
        }
    }

    for (int i = Post::fitting(text, Post::Limit - before); i < text.size(); ++i) {
        QTextCharFormat marked = format(i);
        marked.setBackground(m_excess);
        setFormat(i, 1, marked);
    }
}

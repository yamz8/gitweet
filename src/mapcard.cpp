#include "mapcard.h"

#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QImage>
#include <QLocale>
#include <QPainter>
#include <QPainterPath>
#include <QSaveFile>
#include <QStandardPaths>
#include <qqml.h>

#include <algorithm>

namespace {

QColor mix(const QColor &a, const QColor &b, double amount) {
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * amount, a.greenF() + (b.greenF() - a.greenF()) * amount,
                            a.blueF() + (b.blueF() - a.blueF()) * amount);
}

} // namespace

MapCard::MapCard(QQuickItem *parent) : QQuickPaintedItem(parent) {
    setAntialiasing(true);
    connect(this, &MapCard::changed, this, [this] { update(); });
}

void MapCard::registerType() { qmlRegisterType<MapCard>("Gitweet", 1, 0, "MapCard"); }

void MapCard::paint(QPainter *painter) {
    if (width() <= 0 || height() <= 0)
        return;
    painter->scale(width() / Width, height() / Height);
    draw(painter);
    if (m_corner <= 0)
        return;
    const double round = m_corner * Width / width();
    QPainterPath outside;
    outside.addRect(0, 0, Width, Height);
    outside.addRoundedRect(0, 0, Width, Height, round, round);
    painter->setCompositionMode(QPainter::CompositionMode_DestinationOut);
    painter->fillPath(outside, Qt::black);
}

bool MapCard::validSelection() const {
    if (m_from < 0 || m_to < m_from || m_to >= m_days.size())
        return false;
    const QDate first = m_days[m_from].toMap()["date"].toDate();
    const QDate last = m_days[m_to].toMap()["date"].toDate();
    return first.isValid() && last.isValid() && first <= last && m_days.last().toMap()["week"].toInt() >= 0;
}

void MapCard::draw(QPainter *painter) const {
    painter->setRenderHints(QPainter::Antialiasing | QPainter::TextAntialiasing);
    painter->fillRect(0, 0, Width, Height, m_background);
    if (!validSelection())
        return;

    constexpr int margin = 70;
    const QColor quiet = mix(m_foreground, m_background, 0.16);
    // A picture others see speaks English, like the post it goes with.
    const QLocale english(QLocale::English, QLocale::UnitedStates);
    int sum = 0;
    for (int i = m_from; i <= m_to; ++i)
        sum += m_days[i].toMap()["count"].toInt();
    const QDate first = m_days[m_from].toMap()["date"].toDate(), last = m_days[m_to].toMap()["date"].toDate();

    QFont font = QGuiApplication::font();
    font.setPixelSize(120);
    font.setBold(true);
    painter->setFont(font);
    painter->setPen(m_foreground);
    painter->drawText(QRect(margin, 44, Width - 2 * margin, 140), Qt::AlignLeft | Qt::AlignVCenter, english.toString(sum));

    font.setPixelSize(34);
    font.setBold(false);
    painter->setFont(font);
    painter->setPen(quiet);
    const QString span = first == last ? english.toString(first, "MMMM d, yyyy")
                                       : english.toString(first, first.year() == last.year() ? "MMM d" : "MMM d, yyyy")
                                             + " – " + english.toString(last, "MMM d, yyyy");
    painter->drawText(QRect(margin, 186, Width - 2 * margin, 50), Qt::AlignLeft | Qt::AlignVCenter,
                      QString(sum == 1 ? "contribution" : "contributions") + "  ·  " + span);

    // Half a year reads well at the size X shows a picture; a longer selection
    // gets the whole year. An older one gets the half year it ends.
    constexpr int half = 26;
    const int all = m_days.last().toMap()["week"].toInt() + 1;
    const int firstChosen = m_days[m_from].toMap()["week"].toInt(), lastChosen = m_days[m_to].toMap()["week"].toInt();
    // Keep the grid inside its allotted height even for a partial calendar.
    const int weeks = lastChosen - firstChosen < half ? half : all;
    const int firstWeek = std::max(0, firstChosen >= all - weeks ? all - weeks : lastChosen - weeks + 1);
    const double pitch = double(Width - 2 * margin) / weeks, cell = pitch * 0.8, corner = cell * 0.15;
    const double top = 278 + (290 - 7 * pitch) / 2;
    painter->setPen(Qt::NoPen);
    for (int i = 0; i < m_days.size(); ++i) {
        const QVariantMap day = m_days[i].toMap();
        const int week = day["week"].toInt() - firstWeek;
        if (week < 0 || week >= weeks)
            continue;
        static constexpr double strengths[]{0.0, 0.35, 0.55, 0.78, 1.0};
        const int level = std::clamp(day["level"].toInt(), 0, 4);
        const QColor color = level ? mix(m_background, m_heat, strengths[level]) : mix(m_background, m_foreground, 0.09);
        // The days the post is about stand out from the rest of the year.
        const bool chosen = i >= m_from && i <= m_to;
        const QRectF square(margin + week * pitch, top + day["weekday"].toInt() * pitch, cell, cell);
        painter->setBrush(color);
        painter->drawRoundedRect(square, corner, corner);
        if (chosen) {
            painter->setBrush(Qt::NoBrush);
            painter->setPen(QPen(m_foreground, pitch * 0.09));
            painter->drawRoundedRect(square, corner, corner);
            painter->setPen(Qt::NoPen);
        }
    }

    font.setPixelSize(28);
    painter->setFont(font);
    painter->setPen(quiet);
    painter->drawText(QRect(margin, Height - 88, Width - 2 * margin, 50), Qt::AlignLeft | Qt::AlignVCenter,
                      "github.com/" + m_login);
}

QImage MapCard::image() const {
    if (!validSelection())
        return {};
    QImage image(Width, Height, QImage::Format_RGB32);
    QPainter painter(&image);
    draw(&painter);
    return image;
}

bool MapCard::copy() const {
    const QImage picture = image();
    if (picture.isNull())
        return false;
    QGuiApplication::clipboard()->setImage(picture);
    return true;
}

QString MapCard::save(const QString &directory) const {
    const QImage picture = image();
    if (picture.isNull())
        return {};
    const QString folder = directory.isEmpty() ? QStandardPaths::writableLocation(QStandardPaths::PicturesLocation) : directory;
    if (!QDir().mkpath(folder))
        return {};
    const QString base = folder + "/gitweet-" + QDate::currentDate().toString(Qt::ISODate);
    QString path = base + ".png";
    for (int n = 2; QFile::exists(path); ++n)
        path = base + '-' + QString::number(n) + ".png";
    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    return file.open(QIODevice::WriteOnly) && picture.save(&file, "PNG") && file.commit() ? path : QString();
}

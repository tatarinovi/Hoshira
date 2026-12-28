#pragma once

#include "ink.h"
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <algorithm>
#include <cmath>
#include <numbers>

namespace uncross {
struct Torso {
    explicit Torso(const QDir &street)
        : jacket(load(street, "jacket.png")), folded(load(street, "folded.png")),
          opened(load(street, "open.png")),
          leaning{load(street, "forearm-left.png"), load(street, "forearm-right.png")},
          standing(load(street, "pose-a/jacket-listening.png")) {
        // Cut the sleeve along the hood, the inner sleeve and the seam at
        // the elbow. The overlap at each joint stays under the nearer link.
        core = cut({{94, 120},
                    {345, 120},
                    {345, 224},
                    {309, 236},
                    {303, 239},
                    {308, 269},
                    {306, 304},
                    {301, 356},
                    {295, 367},
                    {282, 376},
                    {151, 376},
                    {126, 354},
                    {135, 320},
                    {143, 287},
                    {152, 250},
                    {155, 221},
                    {130, 214},
                    {115, 224},
                    {94, 220}});
        upper[0] = cut({{40, 210},
                        {112, 210},
                        {145, 217},
                        {154, 222},
                        {146, 275},
                        {130, 313},
                        {122, 319},
                        {80, 325},
                        {52, 305}});
        upper[1] = cut({{307, 231},
                        {310, 243},
                        {305, 260},
                        {306, 289},
                        {305, 320},
                        {310, 335},
                        {334, 337},
                        {353, 335},
                        {362, 308},
                        {343, 219}});
        fore[0] = cut({{36, 309},
                       {61, 301},
                       {83, 303},
                       {109, 314},
                       {125, 324},
                       {130, 340},
                       {126, 349},
                       {141, 364},
                       {139, 382},
                       {137, 392},
                       {130, 392},
                       {124, 394},
                       {116, 400},
                       {112, 409},
                       {118, 422},
                       {106, 428},
                       {27, 421}});
        fore[1] = cut({{302, 336},
                       {318, 326},
                       {333, 334},
                       {359, 345},
                       {374, 360},
                       {373, 432},
                       {308, 432},
                       {314, 416},
                       {314, 409},
                       {310, 402},
                       {306, 398},
                       {299, 395},
                       {290, 398},
                       {289, 375},
                       {302, 360}});
    }

    void draw(QPainter &p, double t) const {
        p.save();
        p.setRenderHint(QPainter::Antialiasing);
        p.setRenderHint(QPainter::SmoothPixmapTransform);
        const double u = smooth(t, 0, 1);
        p.translate(0, 12 * std::sin(std::numbers::pi * t));
        if (t <= 0) {
            p.drawImage(400, 200, jacket);
            p.drawImage(400, 391, folded);
        } else if (t >= 1) {
            p.translate(135, -17);
            p.scale(scale, scale);
            p.drawImage(0, 0, standing);
        } else {
            drawMoving(p, t, u);
        }
        p.restore();
    }

  private:
    static constexpr double scale = 1.625;
    QImage jacket, folded, opened, leaning[2], standing, core, upper[2], fore[2];
    static double smooth(double t, double from, double to) {
        const double a = std::clamp((t - from) / (to - from), 0., 1.);
        return a * a * (3 - 2 * a);
    }
    static QImage load(const QDir &street, const char *name) {
        const QImage img(street.filePath(QString::fromLatin1(name)));
        if (img.isNull()) qFatal("Cannot read Naomi sprite %s", name);
        return img.convertToFormat(QImage::Format_ARGB32_Premultiplied);
    }
    QImage cut(std::initializer_list<QPointF> vertices) const {
        QImage out(400, 440, QImage::Format_ARGB32_Premultiplied);
        out.fill(Qt::transparent);
        QPainter p(&out);
        p.setRenderHint(QPainter::Antialiasing);
        QPainterPath shape;
        shape.addPolygon(QPolygonF(vertices));
        p.setClipPath(shape);
        p.drawImage(0, 0, standing);
        return out;
    }

    // Both thumbs stay out when the fingers enter the trouser pockets.
    static void hand(QPainter &p, bool right, double reveal, double tucked) {
        p.save();
        if (right) {
            p.translate(433, 0);
            p.scale(-1, 1);
        }
        p.setClipRect(right ? QRectF(117, 397, 48, 58) : QRectF(109, 381, 69, 74));
        p.translate((reveal - 1) * (right ? 18 : 23), (reveal - 1) * (right ? 49 : 39));
        const double y = right ? 4 : 0;
        p.translate(0, y);
        QPainterPath curve;
        curve.moveTo(106, 399);
        curve.cubicTo(113, 382, 127, 382, 136, 392);
        if (right) {
            curve.cubicTo(143, 391, 151, 401, 154, 405);
            curve.cubicTo(152, 412, 145, 410, 139, 405);
            curve.lineTo(153, 427);
            curve.quadTo(154, 432, 148, 433);
            curve.quadTo(149, 442, 141, 441);
            curve.quadTo(138, 447, 133, 444);
            curve.quadTo(127, 449, 123, 440);
            curve.lineTo(119, 418);
        } else {
            curve.lineTo(150, 392);
            curve.cubicTo(159, 393, 168, 401, 176, 407);
            curve.cubicTo(176, 414, 164, 412, 155, 406);
            curve.lineTo(168, 425);
            curve.quadTo(170, 432, 163, 433);
            curve.quadTo(165, 440, 156, 440);
            curve.quadTo(155, 447, 149, 445);
            curve.quadTo(145, 450, 138, 445);
            curve.lineTo(126, 430);
        }
        curve.closeSubpath();
        const double depth = 53 * (1 - tucked);
        QPainterPath pocket;
        pocket.moveTo(90, 365);
        pocket.lineTo(185, 365);
        pocket.lineTo(185, 417 + depth);
        pocket.lineTo(right ? 154 : 176, 410 + depth);
        pocket.lineTo(right ? 139 : 155, 405 + depth);
        pocket.lineTo(126, 430 + depth - y);
        pocket.lineTo(90, 460);
        pocket.closeSubpath();
        p.setClipPath(pocket, Qt::IntersectClip);
        QLinearGradient tone(119, 388, 145, 425);
        tone.setColorAt(0, QColor("#bd6f65"));
        tone.setColorAt(.39, QColor("#ffdec7"));
        tone.setColorAt(1, QColor("#ffbc9f"));
        p.setPen(QPen(QColor("#351626"), 1.3, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.setBrush(tone);
        p.drawPath(curve);
        p.setPen(QPen(QColor("#b26157"), .8));
        if (right) {
            p.drawLine(148, 433, 141, 420);
            p.drawLine(141, 441, 134, 425);
            p.drawLine(133, 444, 128, 432);
        } else {
            p.drawLine(163, 433, 154, 419);
            p.drawLine(156, 440, 147, 426);
            p.drawLine(149, 445, 139, 430);
        }
        p.restore();
    }

    // Registration of cloth seams at the shoulder, pendant, zipper and hem.
    // The two prints differ in their cut, even with the jaw and belt aligned.
    // Displacements are relative to the source print. No face or limb is
    // part of this register. The forearms simply pivot over the fabric.
    static QPointF fabric(int x, int y) {
        struct Row {
            int y;
            QPointF delta[8];
        };
        static const Row rows[] = {
            {50, {{0, 0}, {0, 0}, {0, 0}, {10, 0}, {12, 0}, {4, 0}, {0, 0}, {0, 0}}},
            {120, {{0, 3}, {3, 4}, {11, 5}, {5, 5}, {-4, 5}, {-5, 5}, {-13, 16}, {-20, 19}}},
            {160, {{0, 4}, {1, 2}, {1, 6}, {-5, 8}, {-5, 11}, {-8, 9}, {-15, 17}, {-19, 18}}},
            {190, {{0, 6}, {27, 13}, {-5, 6}, {-4, 7}, {-5, 11}, {-10, 13}, {-13, 17}, {-21, 19}}},
            {220, {{6, 15}, {34, 14}, {-4, 9}, {-5, 8}, {-5, 10}, {-12, 12}, {-10, 22}, {-33, 19}}},
            {280, {{7, 16}, {21, 19}, {-15, 18}, {-17, 10}, {-10, 9}, {-5, 37}, {-12, 24}, {-16, 5}}},
            {380, {{-1, 8}, {-10, 17}, {-17, 10}, {-11, 0}, {-5, 0}, {2, -5}, {-21, 0}, {-18, 0}}},
            {440, {{-6, 28}, {-22, 12}, {-17, -6}, {-8, -6}, {-4, -8}, {-7, 0}, {-36, 10}, {-34, 10}}},
            {515, {{-6, 28}, {-21, 12}, {-15, 0}, {-5, 0}, {-11, -2}, {-11, -2}, {-29, 12}, {-34, 10}}}};
        constexpr int columns[] = {140, 210, 280, 330, 380, 420, 480, 540};
        int i = 0, j = 0;
        while (i < 6 && x > columns[i + 1]) ++i;
        while (j < 7 && y > rows[j + 1].y) ++j;
        const auto lerp = [](int a, int sample, int b) {
            return std::clamp((sample - a) / double(b - a), 0., 1.);
        };
        const double h = lerp(columns[i], x, columns[i + 1]);
        const double v = lerp(rows[j].y, y, rows[j + 1].y);
        const auto mix = [i, h](const Row &a) { return (1 - h) * a.delta[i] + h * a.delta[i + 1]; };
        return (1 - v) * mix(rows[j]) + v * mix(rows[j + 1]);
    }

    // Both prints follow the SAME shoulder and elbow at the sampled time.
    // Register the stripe and zipper before blending the fabric detail.
    template <class Paint>
    static void material(QPainter &p, int layer, double amount, const QRect &box, Paint paint) {
        if (amount == 0 || amount == 1) {
            p.save();
            paint(p, amount == 1);
            p.restore();
            return;
        }
        const auto pattern = [&](bool after) {
            QImage cloth(box.size(), QImage::Format_ARGB32_Premultiplied);
            cloth.fill(Qt::transparent);
            QPainter painter(&cloth);
            painter.setRenderHints(p.renderHints());
            painter.translate(-box.topLeft());
            paint(painter, after);
            painter.end();
            return cloth;
        };
        const auto start = pattern(false), end = pattern(true);
        QImage from(box.size(), start.format()), to(box.size(), start.format());
        for (int y = 0; y < box.height(); ++y) {
            auto *first = reinterpret_cast<QRgb *>(from.scanLine(y));
            auto *last = reinterpret_cast<QRgb *>(to.scanLine(y));
            const QPointF fold = layer == 0
                ? QPointF(-26 + 24 * smooth(y, 131, 170), 11 - 21 * smooth(y, 71, 110))
                : QPointF(1, 24 - 49 * smooth(y, 77, 186));
            for (int x = 0; x < box.width(); ++x) {
                const auto d = layer < 0 ? fabric(x, y) : fold;
                const auto a = QPointF(x, y) - amount * d;
                const auto b = a + d;
                first[x] = ink::sample(start, a.x(), a.y());
                last[x] = ink::sample(end, b.x(), b.y());
            }
        }
        ink::blend(from, to, amount);
        p.drawImage(box.topLeft(), from);
    }

    // Lift the outer sleeve first. The elbow swings out while the wrist
    // turns down, then the hand rises just above the pocket before entry.
    void arm(QPainter &p, int side, double t, double u, bool front) const {
        const bool right = side;
        const auto shoulder = right ? QPointF(300, 230) : QPointF(126, 214);
        const auto elbow = right ? QPointF(327, 325) : QPointF(89, 310);
        const auto start = right ? QPointF(768, 352) : QPointF(534, 355);
        const auto end = QPointF(135, -17) + shoulder * scale;
        const double q = right ? t : t - .044;
        const double lift = smooth(q, .095, .53);
        const double settle = smooth(q, .52, .839);
        const double spread = lift - settle;
        const double angle = (right ? 15 : -2) * (1 - u) + (right ? -7 : 7) * spread;
        const double bend = (right ? 85 : -70) * (1 - lift) + (right ? -11 : 14) * spread;
        const double pocketRise = smooth(q, .48, .69) * (1 - smooth(q, .725, .914));
        p.save();
        // Match the original folded sleeve pivots (763,522) and (483,528)
        // before the elbows swing clear of the printed cuffs.
        const auto pivot = right ? QPointF(-7, 10) : QPointF(4, 15);
        p.translate((1 - u) * start + u * end + pivot * (1 - smooth(q, .01, .22)));
        p.rotate(angle);
        p.scale(scale, scale);
        p.translate(elbow - shoulder);
        if (!front) {
            p.setPen(Qt::NoPen);
            QLinearGradient elbowFill(-19, 0, 19, 0);
            elbowFill.setColorAt(0, QColor("#241424"));
            elbowFill.setColorAt(.5, QColor("#44304a"));
            elbowFill.setColorAt(1, QColor("#2a192a"));
            p.setBrush(elbowFill);
            p.drawEllipse(QPointF(0, 0), right ? 23 : 32, right ? 21 : 27);
            p.drawImage(-elbow, upper[side]);
        } else {
            p.translate(0, -17 * pocketRise);
            p.rotate(bend);
            if (q > .188) {
                p.save();
                p.translate(-elbow);
                hand(p, right, smooth(q, .188, .317), smooth(q, .753, .864));
                p.restore();
            }
            const double rolled = smooth(q, .107, .275);
            material(p, side, rolled, {-95, -90, 195, 280}, [&](QPainter &paint, bool after) {
                if (after) {
                    paint.translate(-elbow);
                    paint.drawImage(0, 0, fore[side]);
                } else {
                    paint.scale(1 / scale, 1 / scale);
                    paint.rotate(right ? -100 : 72);
                    const auto v = right ? QPointF(208, 102) : QPointF(58, 88);
                    paint.drawImage(-v, leaning[side]);
                }
            });
        }
        p.restore();
    }

    // Interpolate between the two fixed skeletal landmarks. The shoulder
    // blocks follow the jaw, the bottom hem follows the belt buckle.
    void drawMoving(QPainter &p, double t, double u) const {
        const auto jaw = QPointF(667, 249) * (1 - u) + QPointF(486, 243) * u;
        const auto belt = QPointF(600, 602) * (1 - u) + QPointF(504, 548) * u;
        material(p, -1, smooth(t, .02, .25), {280, 145, 580, 550}, [&](QPainter &paint, bool after) {
            paint.save();
            paint.translate(jaw);
            if (after) {
                const auto shift = belt - jaw;
                paint.shear((shift.x() - 18) / shift.y(), 0);
                paint.scale(scale, scale * shift.y() / 305);
                paint.drawImage(QPointF(-216, -160), core);
            } else {
                paint.drawImage(-267, -49, jacket);
                paint.drawImage(-267, 142, opened);
            }
            paint.restore();
            if (after) {
                arm(paint, 0, t, u, false);
                arm(paint, 1, t, u, false);
            }
        });
        arm(p, 0, t, u, true);
        arm(p, 1, t, u, true);
        if (t < .09) {
            p.save();
            p.translate(jaw);
            p.setOpacity(1 - smooth(t, .015, .09));
            p.drawImage(-267, 142, folded);
            p.restore();
        }
        if (t > .89) {
            p.save();
            p.translate(jaw);
            p.scale(scale, scale);
            p.setOpacity(smooth(t, .89, .955));
            p.drawImage(-216, -160, standing);
            p.restore();
        }
    }
};
} // namespace uncross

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
        : leaning{load(street, "forearm-left.png"), load(street, "forearm-right.png")},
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

    // Use the same shoulder pieces and hood in the resting drawing, during
    // the step, and underneath the separate headphone gesture.
    void saveRest(const QDir &output) const {
        QImage layer(450, 470, QImage::Format_ARGB32_Premultiplied);
        layer.fill(Qt::transparent);
        QPainter p(&layer);
        p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
        p.translate(-400, -200);
        coat(p, 0, 0);
        if (!layer.copy(0, 0, 450, 195).save(output.filePath("jacket.png"))
            || !layer.copy(0, 191, 450, 279).save(output.filePath("open.png")))
            qFatal("Cannot save leaning jacket");
        arm(p, 0, 0, 0, true);
        arm(p, 1, 0, 0, true);
        p.end();
        if (!layer.copy(0, 191, 450, 279).save(output.filePath("folded.png")))
            qFatal("Cannot save crossed arms");
    }

    void draw(QPainter &p, double t, double u, QPointF jaw, bool across = false) const {
        p.save();
        p.translate(jaw - neck(u));
        if (t < 1) {
            coat(p, t, u, across);
            arm(p, 0, t, u, true, across);
            arm(p, 1, t, u, true, across);
        }
        if (t > .89) {
            p.translate(neck(u));
            p.scale(scale, scale);
            p.setOpacity(smooth(t, .89, .955));
            p.drawImage(-216, -160, standing);
        }
        p.restore();
    }

  private:
    static constexpr double scale = 1.625;
    QImage leaning[2], standing, core, upper[2], fore[2];
    static QPointF neck(double u) {
        return QPointF(667, 249) * (1 - u) + QPointF(486, 243) * u;
    }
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

    // Both prints follow the SAME shoulder and elbow at the sampled time.
    // Register the stripe before blending the fabric detail.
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
            // The white stripe bends towards the outside of the elbow.
            // Align its ends and the fold independently of the cuff.
            const QPointF fold = layer == 0
                ? QPointF(-31 - 5 * smooth(y, 107, 121) + 12 * smooth(y, 123, 144)
                              + 22 * smooth(y, 150, 177), -9 + 18 * smooth(y, 89, 143))
                : QPointF(1, 24 - 49 * smooth(y, 77, 186));
            for (int x = 0; x < box.width(); ++x) {
                const auto a = QPointF(x, y) - amount * fold;
                const auto b = a + fold;
                first[x] = ink::sample(start, a.x(), a.y());
                last[x] = ink::sample(end, b.x(), b.y());
            }
        }
        ink::blend(from, to, amount);
        p.drawImage(box.topLeft(), from);
    }

    // Lift the outer sleeve first. The elbow swings out while the wrist
    // turns down, then the hand rises just above the pocket before entry.
    void arm(QPainter &p, int side, double t, double u, bool front, bool across = false) const {
        const bool right = side;
        const auto shoulder = right ? QPointF(300, 230) : QPointF(126, 214);
        const auto elbow = right ? QPointF(327, 325) : QPointF(89, 310);
        const auto start = right ? QPointF(768, 352) : QPointF(534, 355);
        const auto end = QPointF(135, -17) + shoulder * scale;
        const double q = right ? t : t - .044;
        const double lift = smooth(q, .095, .53);
        const double settle = smooth(q, .52, .839);
        const double spread = lift - settle;
        const double swing = across ? smooth(t, .29, .47) : 0;
        const double rotation = across ? (right ? -17 : 16)
            * (1 - smooth(.4 + (t - .5) * 1.2 - (right ? 0 : .035), .17, .48)) : 0;
        const double angle = std::lerp((right ? 15 : -2) * (1 - u) + (right ? -7 : 7) * spread,
                                       rotation, swing);
        const double bend = std::lerp((right ? 85 : -70) * (1 - lift) + (right ? -11 : 14) * spread,
                                      (right ? -28 : 36) - angle, swing);
        const double pocketRise = across ? 0 : smooth(q, .48, .69) * (1 - smooth(q, .725, .914));
        p.save();
        // Match the original folded sleeve pivots (763,522) and (483,528)
        // before the elbows swing clear of the printed cuffs.
        const auto pivot = right ? QPointF(-7, 10) : QPointF(4, 15);
        p.translate((1 - u) * start + u * end + pivot * (1 - smooth(q, .01, .22)));
        // The wall still constrains the outer elbow while the wrists open.
        if (across && right)
            p.translate(-31 * smooth(t, .18, .39) * (1 - smooth(t, .42, .515)), 0);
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
            p.translate(-elbow);
            if (!right) {
                // Cover the shoulder all the way to the folded sleeve.
                p.translate(0, 310);
                p.shear(.25 * (1 - u), 0);
                p.translate(0, -310);
            }
            p.drawImage(0, 0, upper[side]);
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

    // Keep the hood attached to the collar and tilt the hem with the belt.
    void coat(QPainter &p, double t, double u, bool across = false) const {
        p.save();
        p.translate(neck(u));
        const double lean = 1 - u;
        const double trail = across ? u * (1 - smooth(t, .34, .5)) : 0;
        p.rotate(1.5 * lean);
        p.shear(-.21 * lean - .042 * trail, 0);
        p.scale(scale * (1 + .147 * lean), scale * (1 + .162 * lean + .065 * trail));
        p.translate(-216, -160);
        p.setPen(Qt::NoPen);
        p.setBrush(QColor("#241525"));
        p.drawPolygon(QPolygonF{{119, 206}, {151, 216}, {171, 212}, {279, 212},
                                {313, 220}, {313, 255}, {281, 325}, {151, 324}, {126, 234}});
        const auto fabric = p.transform();
        p.restore();
        arm(p, 0, t, u, false, across);
        arm(p, 1, t, u, false, across);
        p.save();
        p.setTransform(fabric);
        p.drawImage(0, 0, core);
        p.restore();
    }
};
} // namespace uncross

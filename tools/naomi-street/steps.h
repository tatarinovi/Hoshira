#pragma once

#include "ink.h"
#include "stockings.h"
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>

#include <algorithm>
#include <array>
#include <cmath>
#include <numbers>

namespace steps {
using Point = QPointF;

inline double smooth(double t) {
    t = std::clamp(t, 0., 1.);
    return t * t * (3 - 2 * t);
}

inline Point mix(Point a, Point b, double t) {
    return a + (b - a) * t;
}

struct Leg {
    Point hip, knee, ankle;

    double heightAt(double z) const {
        return z <= 1 ? std::lerp(hip.y(), knee.y(), z) : std::lerp(knee.y(), ankle.y(), z - 1);
    }
    double station(double y) const {
        return y <= knee.y() ? (y - hip.y()) / (knee.y() - hip.y())
                             : 1 + (y - knee.y()) / (ankle.y() - knee.y());
    }

    // The rear foot in the crossed pose and in B is farther away. Recover
    // this depth from each drawing, then solve the same two rigid links for
    // every frame. As the knee bends toward us the links foreshorten.
    static constexpr double thigh = 290, shin = 336;
    static double sq(double n) { return n * n; }
    double depth() const {
        auto z = [](Point v, double length) {
            return std::sqrt(sq(length) - Point::dotProduct(v, v));
        };
        return z(knee - hip, thigh) - z(ankle - knee, shin);
    }
    static Point bend(Point hip, Point ankle, double kneeX, double depth) {
        // Intersect the thigh and shin circles in the chosen sagittal plane.
        const double upper = sq(thigh) - sq(kneeX - hip.x());
        const double lower = sq(shin) - sq(kneeX - ankle.x());
        const double dy = ankle.y() - hip.y();
        const double distance = std::hypot(dy, depth);
        const double along = (sq(distance) + upper - lower) / (2 * distance);
        const double forward = std::sqrt(std::max(0., upper - sq(along)));
        return {kneeX, hip.y() + (dy * along - depth * forward) / distance};
    }
};

struct Stance {
    Leg planted, stepping;
    QPolygonF shorts, shoeL, shoeR;
};

// All landmarks are measured in the same space as the live Street rig.
// Left and right refer to the drawing. The right leg starts IN FRONT of the
// left leg, steps over it, then comes to rest behind it in the third pose.
inline const Stance poses[] = {
    {{{468, 758}, {438, 1038}, {372, 1347}}, {{590, 785}, {457, 1029}, {304, 1315}},
     {{374, 723}, {380, 738}, {410, 755}, {476, 782}, {517, 795}, {557, 789},
      {604, 796}, {646, 807}, {640, 894}, {684, 874}, {688, 825}, {705, 822},
      {735, 793}, {735, 470}, {352, 470}},
     {{329, 1400}, {336, 1369}, {337, 1353}, {349, 1346}, {371, 1343},
      {400, 1349}, {441, 1350}, {441, 1536}, {296, 1536}, {300, 1440}},
     {{148, 1270}, {292, 1270}, {291, 1292}, {276, 1307}, {324, 1329},
      {335, 1325}, {336, 1350}, {306, 1415}, {281, 1536}, {148, 1536}}},
    {{{395, 756}, {390, 1017}, {374, 1331}}, {{541, 777}, {614, 1018}, {566, 1320}},
     {{293, 747}, {320, 754}, {360, 767}, {439, 791}, {468, 804}, {479, 806},
      {532, 793}, {571, 786}, {567, 844}, {608, 824}, {604, 778}, {640, 772},
      {648, 760}, {634, 691}, {613, 609}, {593, 526}, {572, 493},
      {425, 493}, {386, 539}, {343, 644}},
     {{304, 1313}, {343, 1329}, {365, 1328}, {385, 1327}, {399, 1329},
      {471, 1329}, {471, 1536}, {303, 1536}},
     {{490, 1326}, {543, 1332}, {567, 1330}, {585, 1311}, {615, 1293},
      {761, 1293}, {761, 1536}, {490, 1536}}},
    {{{376, 733}, {420, 1010}, {446, 1332}}, {{530, 742}, {489, 1018}, {488, 1305}},
     {{277, 715}, {305, 734}, {341, 747}, {407, 765}, {447, 773}, {454, 775},
      {491, 775}, {524, 772}, {521, 852}, {565, 830}, {566, 761}, {620, 745},
      {624, 726}, {624, 470}, {270, 470}},
     {{375, 1342}, {406, 1342}, {412, 1334}, {437, 1328}, {467, 1329}, {484, 1341},
      {488, 1352}, {486, 1400}, {490, 1454}, {505, 1480}, {511, 1501}, {514, 1534}, {374, 1534}},
     {}}
};

struct Path {
    int from, to;
    bool across() const { return from == 0 && to == 2; }
    // Leave enough room for the far wrist before uncrossing. Keep the
    // live collar and hit mask on this same trajectory in StreetStance.
    double travel(double t) const {
        const double arc = std::sin(std::numbers::pi * t);
        return smooth(t) + (across() ? .22 * arc * arc : 0);
    }
};

struct Legs {
    explicit Legs(const QDir &street) {
        for (int i = 0; i != 3; ++i) {
            const auto &pose = poses[i];
            auto &layer = layers[i];
            const char *name = i == 0 ? "ground.png" : i == 1 ? "pose-a/ground.png" : "pose-b/ground.png";
            layer.source.load(street.filePath(name));
            if (layer.source.isNull()) qFatal("Missing Street sprite %s", name);
            layer.source = layer.source.convertToFormat(QImage::Format_ARGB32_Premultiplied);
            layer.bounds = i ? QRectF(i == 1 ? 135 : 228, -17, layer.source.width() * 1.625, 1560)
                             : QRectF(150, 550, 590, 986);
            auto cut = [&](const QPolygonF &outline, QSize size, Point ankle = {}, double angle = 0) {
                QImage out(size, QImage::Format_ARGB32_Premultiplied);
                out.fill(Qt::transparent);
                QPainter p(&out);
                p.setRenderHints(QPainter::SmoothPixmapTransform | QPainter::Antialiasing);
                if (!ankle.isNull()) p.translate(100, 45);
                p.rotate(angle);
                p.translate(-ankle);
                QPainterPath mask;
                mask.addPolygon(outline);
                p.setClipPath(mask);
                p.drawImage(layer.bounds, layer.source);
                p.end();
                return out;
            };
            layer.shorts = cut(pose.shorts, {750, 910});
            if (i == 1) pockets(layer.shorts);
            layer.shoeL = cut(pose.shoeL, {302, 295}, pose.planted.ankle);
            if (i < 2) layer.shoeR = cut(pose.shoeR, {302, 295}, pose.stepping.ankle, i == 0 ? -21 : 0);
        }
        for (bool left : {true, false}) {
            // A exposes both legs, so it supplies the fabric hidden in the other views.
            for (int pose : {1, 0, 2}) layers[pose].fabric[left] = stocking(pose, left);
        }
        // Only the inside of the rear shoe is hidden by the nearer one.
        // Complete that portion with the matching front view at the same tilt.
        layers[2].shoeR = QImage(layers[2].shoeL.size(), layers[2].shoeL.format());
        layers[2].shoeR.fill(Qt::transparent);
        QPainter heel(&layers[2].shoeR);
        heel.setRenderHint(QPainter::SmoothPixmapTransform);
        heel.translate(91, 42);
        heel.rotate(-4);
        heel.drawImage(-100, -45, layers[2].shoeL);
        heel.resetTransform();
        heel.setCompositionMode(QPainter::CompositionMode_SourceAtop);
        heel.fillRect(heel.viewport(), QColor("#34290c29"));
        heel.end();
        auto &back = layers[2];
        const auto origin = poses[2].stepping.ankle - Point(100, 45) - back.bounds.topLeft();
        const double pixel = back.bounds.width() / back.source.width();
        for (int y = 0; y < back.shoeR.height(); ++y) {
            auto *row = reinterpret_cast<QRgb *>(back.shoeR.scanLine(y));
            const double seam = 78 + 22 * smooth((y - 60) / 28.) + 26 * smooth((y - 172) / 62.);
            for (int x = int(seam); x < 185; ++x) {
                const auto art = ink::sample(back.source, (x + origin.x()) / pixel, (y + origin.y()) / pixel);
                const double cuff = 42 - 21 * smooth((x - 105) / 12.);
                row[x] = ink::mix(row[x], art, smooth((x - seam) / 10) * smooth((y - cuff) / 4));
            }
        }
    }

    void draw(QPainter &p, Path path, double t) const {
        if (t <= 0 || t >= 1) {
            const auto &end = layers[t >= 1 ? path.to : path.from];
            p.drawImage(end.bounds, end.source);
            return;
        }
        // Carry the original ink into the first weight transfer and back
        // through the landing. Match the tights to the bent knee outline,
        // and finish matching the shoes before the toe leaves the floor.
        const double distance = std::min(t, 1 - t);
        if (distance >= .125) {
            strideFrame(p, path, t);
            return;
        }
        const auto &rest = layers[t > .5 ? path.to : path.from];
        const QRect box(132, 470, 700, 1060);
        QImage still(box.size(), QImage::Format_ARGB32_Premultiplied);
        still.fill(Qt::transparent);
        QPainter original(&still);
        original.setRenderHint(QPainter::SmoothPixmapTransform);
        original.translate(-box.topLeft());
        original.drawImage(rest.bounds, rest.source);
        original.end();
        QImage step(box.size(), still.format());
        step.fill(Qt::transparent);
        QPainter moving(&step);
        moving.translate(-box.topLeft());
        strideFrame(moving, path, t);
        moving.end();
        ink::blendRows(still, step, [&](int row) {
            const double boot = smooth((box.y() + row - 1130) / 140.);
            return smooth(distance / std::lerp(.125, .074, boot));
        });
        p.drawImage(box.topLeft(), still);
    }

private:
    void strideFrame(QPainter &p, Path path, double t) const {
        p.save();
        p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
        const auto &a = poses[path.from], &b = poses[path.to];
        const double w = path.travel(t);
        const Point drop(0, 12 * std::sin(std::numbers::pi * t));
        auto stride = [&](bool left) {
            const Leg &from = left ? a.planted : a.stepping, &to = left ? b.planted : b.stepping;
            const double u = path.to == 1 ? (left ? w : smooth((t - .08) / .84))
                                       : left ? smooth((t - .57) / .39) : smooth((t - .03) / .51);
            const double arc = std::sin(std::numbers::pi * u);
            const double lift = arc * (left ? (path.to == 2 ? 27 : 0) : (path.from ? 39 : 66));
            const Point hip = mix(from.hip, to.hip, w) + drop;
            // Plant the far sole before the near foot lifts. After the
            // second landing the supporting heel can recede into depth.
            const double plant = path.across() && !left
                ? 31 * smooth((t - .35) / .19) * (1 - smooth((t - .89) / .11)) : 0;
            const Point ankle = mix(from.ankle, to.ankle, u) + Point(0, plant - lift);
            // As the crossed foot clears the supporting leg the knees
            // open out, leaving room to transfer weight to the far foot.
            const double separation = path.across() ? std::pow(std::sin(std::numbers::pi * t), 2) : 0;
            const double kneeX = (left ? -16 : 45) * separation + mix(from.knee, to.knee, w).x() + (left ? -.26 : .24) * lift
                + .31 * (ankle.x() - mix(from.ankle, to.ankle, w).x());
            const Point knee = Leg::bend(hip, ankle, kneeX, std::lerp(from.depth(), to.depth(), u));
            leg(p, path, left, {hip, knee, ankle}, w);
            shoe(p, path, left, ankle, u);
        };
        const bool rightInFront = path.to == 1 || (path.across() && t < .55);
        stride(rightInFront);
        stride(!rightInFront);
        clothes(p, path, w, drop);
        p.restore();
    }

    struct Layer {
        QImage source, shorts, shoeL, shoeR;
        QImage fabric[2];
        QRectF bounds;
    };
    std::array<Layer, 3> layers;

    // In pose A the artist left the hands and cuffs in front of the pockets.
    // Continue both pocket openings underneath the animated hands.
    static void pockets(QImage &shorts) {
        QPainter p(&shorts);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(QPen(QColor("#160d1c"), 2, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        QLinearGradient cloth(368, 551, 386, 695);
        cloth.setColorAt(0, QColor("#211625"));
        cloth.setColorAt(.54, QColor("#382437"));
        cloth.setColorAt(1, QColor("#503044"));
        p.setBrush(cloth);
        p.drawPolygon(QPolygonF{{336, 672}, {369, 575}, {391, 568}, {358, 667}});
        p.drawPolygon(QPolygonF{{329, 678}, {347, 628}, {367, 622}, {407, 636}, {424, 648},
                                {418, 655}, {367, 643}, {339, 687}});
        p.drawPolygon(QPolygonF{{598, 590}, {603, 574}, {632, 656}, {628, 677},
                                {612, 648}, {591, 658}, {587, 646}, {606, 636}});
    }

    // Register seams before mixing the two views of the same fabric. Each
    // triangle is cut in target space, so adjacent panels share a pixel edge.
    template<size_t N>
    using Net = Point[N][6];
    template<size_t N>
    static QImage panels(QRect rect, const QImage &a, const QImage &b,
                         const Net<N> &start, const Net<N> &end, double w, double shade) {
        if (shade > 0 && shade < 1) {
            auto front = panels(rect, a, b, start, end, w, 0);
            ink::blend(front, panels(rect, a, b, start, end, w, 1), shade);
            return front;
        }
        auto basis = [](Point m, Point n, Point k) {
            return QTransform(n.x()-m.x(), n.y()-m.y(), k.x()-m.x(), k.y()-m.y(), m.x(), m.y());
        };
        QImage out(rect.size(), QImage::Format_ARGB32_Premultiplied);
        out.fill(Qt::transparent);
        QPainter p(&out);
        p.setRenderHint(QPainter::SmoothPixmapTransform);
        p.translate(-rect.topLeft());
        p.setCompositionMode(QPainter::CompositionMode_Source);
        auto patch = [&](int row, int col, int d) {
            const int i = row + d, j = col + d;
            auto sample = [&](const Net<N> &mesh) {
                return basis(mesh[row][col], mesh[row][j], mesh[i][j]);
            };
            const Point m = mix(start[row][col], end[row][col], w);
            const Point n = mix(start[row][j], end[row][j], w);
            const Point k = mix(start[i][j], end[i][j], w);
            const auto target = basis(m, n, k);
            QPainterPath mask;
            mask.addPolygon(QPolygonF{m, n, k});
            p.save();
            p.setClipPath(mask);
            const auto base = p.transform();
            p.setTransform(sample(shade == 0 ? start : end).inverted() * target * base);
            p.drawImage(0, 0, shade == 0 ? a : b);
            p.restore();
        };
        for (int i = 1; i < int(N); ++i)
            for (int j = 1; j < 6; ++j) {
                patch(i - 1, j - 1, 1);
                patch(i, j, -1);
            }
        p.end();
        return out;
    }

    // Unwrap the painted tights once. Sample the crease, highlights and
    // cast shadows relative to the same joints in all three drawings.
    QImage stocking(int pose, bool left) const {
        const auto &layer = layers[pose];
        const auto &link = left ? poses[pose].planted : poses[pose].stepping;
        const auto &other = left ? poses[pose].stepping : poses[pose].planted;
        const double scale = layer.bounds.width() / layer.source.width();
        const bool behind = (pose == 0 && left) || (pose == 2 && !left);
        constexpr int knee = Stocking::kneeRow;
        QImage fabric(Stocking::width, 2 * knee + 1, QImage::Format_ARGB32_Premultiplied);
        // Travel away from the knee. Where the hem, hanging strap or
        // sneaker covers the fabric, extend the last visible texel along
        // that same meridian instead of picking up the garment's outline.
        for (int dir : {-1, 1}) {
            for (int i = knee; i >= 0 && i < fabric.height(); i += dir) {
                auto *row = reinterpret_cast<QRgb *>(fabric.scanLine(i));
                const double z = double(i) / knee;
                const double y = link.heightAt(z);
                const auto ring = Stocking::section(pose, left, z);
                const auto near = Stocking::section(pose, !left, other.station(y));
                for (int j = 0; j < fabric.width(); ++j) {
                    const double u = double(j) / (fabric.width() - 1);
                    const double x = std::clamp(ring.at(u), ring.left + 4, ring.right - 4);
                    const auto color = ink::sample(layer.source, (x - layer.bounds.x()) / scale - .5,
                                                   (y - layer.bounds.y()) / scale - .5);
                    const bool covered = (y < layer.shorts.height() && qAlpha(layer.shorts.pixel(int(x), int(y))))
                        || y > link.ankle.y() - (left ? 10 : 29) || qAlpha(color) < 250
                        || qRed(color) < 40 || qRed(color) <= qBlue(color);
                    if (covered && i != knee) {
                        row[j] = fabric.pixel(j, i - dir);
                        continue;
                    }
                    // Restore only the patch occluded by the other leg.
                    const double clear = left ? near.left - x : x - near.right;
                    row[j] = behind ? ink::mix(layers[1].fabric[left].pixel(j, i), color,
                                               smooth((clear - 4) / 18)) : color;
                }
            }
        }
        return fabric;
    }

    void leg(QPainter &p, Path path, bool left, const Leg &now, double w) const {
        const auto &a = left ? poses[path.from].planted : poses[path.from].stepping;
        const auto &b = left ? poses[path.to].planted : poses[path.to].stepping;
        const auto &from = layers[path.from].fabric[left], &to = layers[path.to].fabric[left];
        // Keep the ring widths while the IK solution moves the knee and
        // ankle off their straight paths. Smooth only the bend at the knee.
        const double knee = now.knee.x() - std::lerp(a.knee.x(), b.knee.x(), w);
        const double foot = now.ankle.x() - std::lerp(a.ankle.x(), b.ankle.x(), w);
        const int top = int(now.hip.y()) - 48;
        QImage strip(700, int(now.ankle.y()) + 30 - top, from.format());
        strip.fill(Qt::transparent);
        for (int i = 0; i < strip.height(); ++i) {
            const double z = now.station(top + i + .5);
            const auto start = Stocking::section(path.from, left, z);
            const auto end = Stocking::section(path.to, left, z);
            const double delta = std::lerp(z * knee, knee + (z - 1) * (foot - knee), smooth((z - .84) / .32));
            const double lo = std::lerp(start.left, end.left, w) + delta - 132;
            const double hi = std::lerp(start.right, end.right, w) + delta - 132;
            auto *row = reinterpret_cast<QRgb *>(strip.scanLine(i));
            const double v = z * Stocking::kneeRow;
            for (int x = std::max(0, int(lo) - 2); x <= std::min(strip.width() - 1, int(hi) + 2); ++x) {
                const double u = (x + .5 - lo) / (hi - lo) * (Stocking::width - 1);
                const auto color = ink::mix(ink::sample(from, u, v), ink::sample(to, u, v), w);
                const double edge = std::min(x + .5 - lo, hi - x - .5);
                const auto tint = ink::mix(qRgb(27, 15, 28), color, smooth(edge - .6));
                const int alpha = qRound(255 * std::clamp(edge + 1.5, 0., 1.));
                row[x] = qPremultiply(qRgba(qRed(tint), qGreen(tint), qBlue(tint), alpha));
            }
        }
        p.drawImage(132, top, strip);
    }

    void shoe(QPainter &p, Path path, bool left, Point ankle, double u) const {
        // Four shoe views, registered by their cuff, laces and the two edges
        // of the sole. The toe turns out during the step, not on the ground.
        // The knot, final lace, toe seam and tread share the same grid
        // even when the toe points towards us instead of sideways.
        static const Net<8> views[] = {
            {{{0,0},{52,0},{82,0},{105,0},{138,0},{301,0}},
             {{0,42},{52,41},{75,47},{105,50},{136,46},{301,46}},
             {{0,92},{51,91},{76,88},{105,99},{134,94},{301,93}},
             {{0,141},{25,136},{62,128},{101,134},{123,131},{301,131}},
             {{0,167},{46,172},{60,176},{99,179},{127,184},{301,184}},
             {{0,197},{39,205},{60,213},{102,236},{134,226},{301,224}},
             {{0,240},{54,244},{73,262},{103,270},{127,255},{301,263}},
             {{0,294},{54,294},{73,294},{103,294},{138,294},{301,294}}},
            {{{0,0},{57,0},{108,0},{145,0},{161,0},{301,0}},
             {{0,55},{57,56},{100,57},{136,31},{158,52},{301,55}},
             {{0,80},{58,78},{105,80},{144,77},{163,76},{301,76}},
             {{0,112},{59,112},{109,110},{157,110},{180,113},{301,114}},
             {{0,150},{50,148},{131,155},{180,156},{211,146},{301,146}},
             {{0,164},{47,164},{124,186},{190,200},{259,184},{301,184}},
             {{0,210},{41,210},{123,222},{190,239},{268,218},{301,219}},
             {{0,294},{41,294},{123,294},{190,294},{268,294},{301,294}}},
            {{{0,0},{52,0},{77,0},{100,0},{137,0},{301,0}},
             {{0,46},{54,51},{75,44},{100,42},{136,48},{301,48}},
             {{0,87},{54,86},{77,84},{101,86},{142,86},{301,86}},
             {{0,119},{59,118},{76,119},{102,118},{139,118},{301,118}},
             {{0,152},{56,154},{71,155},{105,154},{143,153},{301,155}},
             {{0,191},{49,188},{68,198},{107,201},{155,191},{301,191}},
             {{0,230},{46,231},{76,239},{110,241},{163,225},{301,229}},
             {{0,294},{46,294},{76,294},{110,294},{163,294},{301,294}}},
            {{{0,0},{58,0},{83,0},{101,0},{137,0},{301,0}},
             {{0,46},{64,54},{84,44},{101,42},{138,50},{301,50}},
             {{0,86},{62,82},{83,85},{100,87},{143,82},{301,82}},
             {{0,114},{62,113},{80,113},{96,114},{136,111},{301,112}},
             {{0,151},{52,151},{72,150},{92,151},{133,150},{301,150}},
             {{0,180},{38,180},{57,190},{89,192},{140,183},{301,184}},
             {{0,218},{34,217},{58,225},{88,227},{135,216},{301,218}},
             {{0,294},{34,294},{58,294},{88,294},{140,294},{301,294}}}
        };
        const auto &a = layers[path.from], &b = layers[path.to];
        const double shade = smooth((u - .38) / .24);
        p.save();
        p.translate(ankle);
        if (left) {
            if (path.to == 1) {
                // Lock the bearing sole to the floor through the turn. Both
                // views have different tread, even after aligning the laces.
                const auto shoe = panels(a.shoeL.rect(), a.shoeL, b.shoeL, views[3], views[2], u, shade);
                int bottom = shoe.height() - 1;
                for (; bottom > 0; --bottom) {
                    const auto *row = reinterpret_cast<const QRgb *>(shoe.constScanLine(bottom));
                    if (std::any_of(row, row + shoe.width(), [](QRgb c) { return qAlpha(c) > 128; })) break;
                }
                p.drawImage(Point(-100, 1529 - bottom - ankle.y()), shoe);
            } else {
                p.drawImage(-100, -45, panels(a.shoeL.rect(), a.shoeL, b.shoeL,
                                              views[path.from ? 2 : 3], views[2], u, shade));
            }
        } else {
            p.rotate((path.from ? 0 : 21 * (1 - u)) + 7 * std::sin(std::numbers::pi * u));
            p.drawImage(-100, -45, panels(a.shoeR.rect(), a.shoeR, b.shoeR, views[path.from], views[path.to], u, shade));
        }
        p.restore();
    }

    void clothes(QPainter &p, Path path, double w, Point drop) const {
        // Left hem, keyring, buckle, both edges of the strap and right hem.
        static const Net<6> seams[] = {
            {{{359,480}, {531,480}, {596,480}, {635,480}, {690,480}, {746,480}},
             {{359,580}, {552,596}, {600,602}, {643,608}, {685,620}, {746,630}},
             {{359,637}, {544,629}, {581,637}, {646,643}, {684,656}, {746,641}},
             {{359,699}, {522,693}, {552,693}, {647,697}, {683,704}, {746,717}},
             {{359,735}, {478,785}, {517,797}, {646,807}, {687,814}, {746,822}},
             {{359,906}, {463,906}, {504,906}, {640,894}, {683,873}, {746,906}}},
            {{{279,480}, {454,480}, {504,480}, {552,480}, {594,480}, {666,480}},
             {{279,526}, {460,545}, {504,548}, {550,551}, {585,554}, {666,556}},
             {{279,575}, {456,582}, {498,578}, {553,578}, {586,580}, {666,590}},
             {{279,655}, {445,653}, {487,657}, {565,661}, {599,656}, {666,655}},
             {{279,747}, {425,786}, {469,804}, {570,786}, {605,782}, {666,770}},
             {{279,866}, {421,866}, {466,866}, {567,844}, {608,824}, {666,860}}},
            {{{266,480}, {418,480}, {482,480}, {524,480}, {563,480}, {644,480}},
             {{266,560}, {430,571}, {485,577}, {524,583}, {559,585}, {644,578}},
             {{266,604}, {434,612}, {476,609}, {524,611}, {564,613}, {644,624}},
             {{266,674}, {414,676}, {460,676}, {527,679}, {565,676}, {644,667}},
             {{266,717}, {409,761}, {452,774}, {526,770}, {564,762}, {644,745}},
             {{266,890}, {404,887}, {444,884}, {522,852}, {566,830}, {644,866}}}
        };
        const QRect rect(260, 470, 495, 440);
        // Both views share buckle and ring positions through the seam mesh.
        const double view = smooth((w - (path.from ? .57 : .4)) / .38);
        p.drawImage(rect.topLeft() + drop, panels(rect, layers[path.from].shorts, layers[path.to].shorts,
                                                seams[path.from], seams[path.to], w, view));
    }
};
} // namespace steps

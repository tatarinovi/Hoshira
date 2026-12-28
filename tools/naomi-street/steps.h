#pragma once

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
     {}, {}}
};

struct Legs {
    explicit Legs(const QDir &street) {
        for (int i = 0; i != 3; ++i) {
            const auto &pose = poses[i];
            auto &layer = layers[i];
            const char *name = i == 0 ? "ground.png" : i == 1 ? "pose-a/ground.png" : "pose-b/ground.png";
            layer.source.load(street.filePath(name));
            if (layer.source.isNull()) qFatal("Missing Street sprite %s", name);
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
            if (i < 2) {
                layer.shoeL = cut(pose.shoeL, {302, 295}, pose.planted.ankle);
                layer.shoeR = cut(pose.shoeR, {302, 295}, pose.stepping.ankle, i == 0 ? -21 : 0);
            }
            // Keep the original stocking shading at rest. Exclude ink and
            // the belt tail so there can never be a second leg contour.
            layer.shading = layer.source;
            for (int y = 0; y < layer.shading.height(); ++y) {
                const double height = layer.bounds.y() + layer.bounds.height() * y / layer.shading.height();
                const double fade = smooth((height - 812) / 75) * smooth((1280 - height) / 65);
                auto *row = reinterpret_cast<QRgb *>(layer.shading.scanLine(y));
                for (int x = 0; x < layer.shading.width(); ++x) {
                    const QRgb c = row[x];
                    const double body = smooth((qRed(c) - 44) / 22.) * smooth((145 - qRed(c)) / 27.);
                    row[x] = qPremultiply(qRgba(qRed(c), qGreen(c), qBlue(c), int(fade * body * qAlpha(c))));
                }
            }
        }
        // The far shoe is partly hidden in B. Use the matching front view
        // from A while the feet are still apart.
        layers[2].shoeR = layers[1].shoeL;
        QPainter heel(&layers[2].shoeR);
        heel.setCompositionMode(QPainter::CompositionMode_SourceAtop);
        heel.fillRect(heel.viewport(), QColor("#24133439"));
    }

    void draw(QPainter &p, int pair, double t) const {
        if (t <= 0 || t >= 1) {
            const auto &end = layers[pair + (t >= 1)];
            p.drawImage(end.bounds, end.source);
            return;
        }
        p.save();
        p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
        const auto &a = poses[pair], &b = poses[pair + 1];
        const double w = smooth(t);
        const Point drop(0, 12 * std::sin(std::numbers::pi * t));
        auto stride = [&](bool left) {
            const Leg &from = left ? a.planted : a.stepping, &to = left ? b.planted : b.stepping;
            const double u = pair == 0 ? (left ? w : smooth((t - .08) / .84))
                                       : left ? smooth((t - .57) / .39) : smooth((t - .03) / .51);
            const double arc = std::sin(std::numbers::pi * u);
            const double lift = arc * (left ? (pair ? 27 : 0) : (pair ? 39 : 66));
            const Point hip = mix(from.hip, to.hip, w) + drop;
            const Point ankle = mix(from.ankle, to.ankle, u) - Point(0, lift);
            const double kneeX = mix(from.knee, to.knee, w).x() + (left ? -.26 : .24) * lift
                + .31 * (ankle.x() - mix(from.ankle, to.ankle, w).x());
            const Point knee = Leg::bend(hip, ankle, kneeX, std::lerp(from.depth(), to.depth(), u));
            const double calf = left ? -22 : pair ? std::lerp(-18., 9., w) : -18;
            leg(p, hip, knee, ankle, left, calf);
            shoe(p, pair, left, ankle, u);
        };
        stride(pair == 0);
        stride(pair != 0);
        if (t < .16 || t > .84) {
            const auto &rest = layers[pair + (t > .5)];
            p.save();
            p.setCompositionMode(QPainter::CompositionMode_SourceAtop);
            p.setOpacity(1 - smooth(std::min(t, 1 - t) / .16));
            p.drawImage(rest.bounds, rest.shading);
            p.restore();
        }
        clothes(p, pair, w, drop);
        p.restore();
    }

private:
    struct Layer {
        QImage source, shorts, shoeL, shoeR, shading;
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
            if (shade < 1) {
                p.setTransform(sample(start).inverted() * target * base);
                p.drawImage(0, 0, a);
            }
            if (shade > 0) {
                p.setOpacity(shade);
                p.setTransform(sample(end).inverted() * target * base);
                p.drawImage(0, 0, b);
            }
            p.restore();
        };
        for (int i = 1; i < int(N); ++i)
            for (int j = 1; j < 6; ++j) {
                patch(i - 1, j - 1, 1);
                patch(i, j, -1);
            }
        p.end();
        // Keep a single opaque contour between slightly different outlines.
        if (shade > 0 && shade < 1) {
            for (int y = 0; y < out.height(); ++y) {
                auto *row = reinterpret_cast<QRgb *>(out.scanLine(y));
                for (int x = 0; x < out.width(); ++x) {
                    const int alpha = qAlpha(row[x]);
                    if (alpha == 0 || alpha == 255) continue;
                    const int coverage = std::clamp(16 * (alpha - 120), 0, 255);
                    const auto rgb = qUnpremultiply(row[x]);
                    row[x] = qPremultiply(qRgba(qRed(rgb), qGreen(rgb), qBlue(rgb), coverage));
                }
            }
        }
        return out;
    }

    static void leg(QPainter &p, Point hip, Point knee, Point ankle, bool left, double calf) {
        auto normal = [](Point d) { return Point(d.y(), -d.x()) / std::hypot(d.x(), d.y()); };
        const Point high = normal(knee - hip), low = normal(ankle - knee);
        const Point h = hip - (knee - hip) * .15;
        QPainterPath path;
        path.moveTo(h - high * 68);
        auto side = [&](double sign) {
            const Point top = high * sign, bottom = low * sign;
            QPainterPath s;
            s.moveTo(h + top * 68);
            s.cubicTo(mix(h, knee, .28) + top * 84, mix(h, knee, .65) + top * 53,
                      mix(h, knee, .83) + top * 44);
            s.cubicTo(mix(h, knee, .95) + top * 38, mix(knee, ankle, .05) + bottom * 39,
                      mix(knee, ankle, .17) + bottom * 44);
            s.cubicTo(mix(knee, ankle, .38) + bottom * 61 + low * calf,
                      mix(knee, ankle, .62) + bottom * 32 + low * (calf * .35),
                      ankle + bottom * 26);
            s.lineTo(ankle + (ankle - knee) * .12 + bottom * 23);
            return s;
        };
        path.connectPath(side(-1));
        path.connectPath(side(1).toReversed());
        path.closeSubpath();
        p.setPen(QPen(QColor("#160e19"), 2, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        QLinearGradient tights(hip, ankle);
        tights.setColorAt(0, QColor("#291c2a"));
        tights.setColorAt(.11, QColor("#563448"));
        tights.setColorAt(.24, QColor("#6c4255"));
        tights.setColorAt(.49, QColor("#5e384a"));
        tights.setColorAt(.60, QColor("#664054"));
        tights.setColorAt(1, QColor("#43283a"));
        p.setBrush(tights);
        p.drawPath(path);
        p.save();
        p.setClipPath(path, Qt::IntersectClip);
        // Narrow highlights on the tights stay attached to the two links.
        for (const Point center : {mix(hip, knee, .39), mix(knee, ankle, .38)}) {
            QRadialGradient sheen(center, 80);
            sheen.setColorAt(0, QColor("#1cd49399"));
            sheen.setColorAt(1, QColor("#00d49399"));
            p.fillPath(path, sheen);
        }
        p.translate(knee);
        p.rotate(std::atan2(high.y(), high.x()) * 180 / std::numbers::pi);
        QRadialGradient hollow({0, 24}, 46);
        hollow.setColorAt(0, QColor("#34241124"));
        hollow.setColorAt(1, QColor("#00241124"));
        QPainterPath fold;
        const double sign = left ? -1 : 1;
        fold.moveTo(-22 * sign, -12);
        fold.quadTo(9 * sign, 18, 23 * sign, -30);
        fold.lineTo(8 * sign, 58);
        fold.lineTo(-8 * sign, 64);
        p.fillPath(fold, hollow);
        p.restore();
    }

    void shoe(QPainter &p, int pair, bool left, Point ankle, double u) const {
        // Four shoe views, registered by their cuff, laces and the two edges
        // of the sole. The toe turns out during the step, not on the ground.
        static const Net<7> views[] = {
            {{{0,0},{58,0},{85,0},{133,0},{161,0},{301,0}},
             {{0,42},{55,42},{80,44},{124,46},{146,48},{301,48}},
             {{0,90},{55,92},{79,94},{128,94},{138,95},{301,95}},
             {{0,160},{31,160},{71,161},{123,161},{128,165},{301,169}},
             {{0,202},{42,203},{62,218},{126,231},{135,218},{301,221}},
             {{0,260},{48,240},{71,259},{119,268},{134,252},{301,268}},
             {{0,294},{45,294},{73,294},{122,294},{154,294},{301,294}}},
            {{{0,0},{50,0},{99,0},{147,0},{173,0},{301,0}},
             {{0,55},{57,55},{99,55},{149,32},{162,56},{301,66}},
             {{0,91},{58,90},{119,79},{154,74},{164,92},{301,99}},
             {{0,145},{48,145},{154,135},{195,142},{223,162},{301,179}},
             {{0,172},{43,167},{155,195},{234,191},{257,186},{301,198}},
             {{0,230},{41,210},{153,232},{245,229},{270,210},{301,226}},
             {{0,294},{44,294},{153,294},{244,294},{272,294},{301,294}}},
            {{{0,0},{50,0},{83,0},{126,0},{145,0},{301,0}},
             {{0,51},{58,48},{76,45},{121,44},{139,46},{301,48}},
             {{0,92},{57,90},{84,89},{134,88},{144,89},{301,90}},
             {{0,149},{51,149},{78,154},{141,154},{146,154},{301,154}},
             {{0,194},{49,194},{71,199},{142,199},{152,194},{301,194}},
             {{0,240},{45,230},{72,238},{141,234},{157,226},{301,240}},
             {{0,294},{44,294},{72,294},{151,294},{182,294},{301,294}}},
            {{{0,0},{50,0},{80,0},{121,0},{145,0},{301,0}},
             {{0,51},{58,48},{76,45},{121,44},{139,46},{301,48}},
             {{0,92},{57,90},{78,87},{126,86},{141,89},{301,90}},
             {{0,145},{42,145},{54,150},{121,150},{142,150},{301,152}},
             {{0,187},{32,179},{55,191},{124,189},{145,178},{301,190}},
             {{0,232},{31,212},{58,226},{123,223},{144,210},{301,213}},
             {{0,294},{44,294},{72,294},{151,294},{182,294},{301,294}}}
        };
        const auto &a = layers[pair], &b = layers[pair+1];
        const double shade = smooth((u - .38) / .24);
        p.save();
        p.translate(ankle);
        if (left) {
            if (!pair) {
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
                p.drawImage(-100, -45, a.shoeL);
            }
        } else {
            p.rotate((pair ? 0 : 21 * (1 - u)) + 7 * std::sin(std::numbers::pi * u));
            p.drawImage(-100, -45, panels(a.shoeR.rect(), a.shoeR, b.shoeR, views[pair], views[pair+1], u, shade));
        }
        p.restore();
    }

    void clothes(QPainter &p, int pair, double w, Point drop) const {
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
        // Use a single view of the hardware. Change pocket detail while the
        // moving hands pass the side seams, never cross-fade the keyring.
        const double view = w >= (pair ? .76 : .59) ? 1 : 0;
        p.drawImage(rect.topLeft() + drop, panels(rect, layers[pair].shorts, layers[pair+1].shorts,
                                                seams[pair], seams[pair+1], w, view));
    }
};
} // namespace steps

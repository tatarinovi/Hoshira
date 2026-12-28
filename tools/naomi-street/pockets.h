#pragma once

#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <cmath>
#include <cstddef>
#include <initializer_list>
#include <numbers>

namespace pockets {
struct Torso {
    explicit Torso(const QDir &street)
        : a(street.filePath("pose-a/jacket-listening.png")),
          b(street.filePath("pose-b/jacket-listening.png")) {
        if (a.size() != QSize(400, 960) || b.size() != QSize(320, 960))
            qFatal("Missing Street listening poses");
    }

    void draw(QPainter &p, double t) const {
        const double w = ease(t);
        p.save();
        p.translate(135 + 93 * w, -17 + 12 * std::sin(std::numbers::pi * t));
        p.scale(scale, scale);
        if (t <= 0 || t >= 1) {
            p.drawImage(0, 0, t <= 0 ? a : b);
        } else {
            p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
            lining(p, w);
            if (t < tuckStart) {
                arm(p, t, w, false);
                arm(p, t, w, true);
            } else {
                tuck(p, w);
            }
            coat(p, w);
        }
        p.restore();
    }

private:
    using P = QPointF;
    static constexpr double scale = 1.625;
    static constexpr double tuckStart = .68;
    QImage a, b;

    static double ease(double t) {
        t = qBound(0., t, 1.);
        return t * t * (3 - 2 * t);
    }

    static QPainterPath outline(std::initializer_list<P> points) {
        QPainterPath path;
        path.addPolygon(QPolygonF(points));
        path.closeSubpath();
        return path;
    }

    // Cloth landmarks follow the collar, both zip seams, the moon and the hem.
    // Register each panel before interpolating its shading, keeping the hardware
    // in one place as the shoulders roll back. No limb is part of this mesh.
    struct Stitch {
        P from, to;
        P at(double w) const { return from * (1 - w) + to * w; }
    };
    static QTransform basis(P x, P y, P z) {
        return {y.x() - x.x(), y.y() - x.y(), z.x() - x.x(), z.y() - x.y(), x.x(), x.y()};
    }

    template <std::size_t Rows, std::size_t Columns>
    static void cloth(QPainter &p, const Stitch (&seams)[Rows][Columns], double w, const QImage &a,
                      const QImage &b) {
        const auto panel = [&](const QImage &sprite, bool end) {
            QImage cloth(340, 410, QImage::Format_ARGB32_Premultiplied);
            cloth.fill(Qt::transparent);
            QPainter q(&cloth);
            q.setRenderHint(QPainter::SmoothPixmapTransform);
            const auto patch = [&](Stitch a, Stitch b, Stitch c) {
                const auto source = end ? basis(a.to, b.to, c.to) : basis(a.from, b.from, c.from);
                const auto target = basis(a.at(w), b.at(w), c.at(w));
                q.setClipPath(outline({a.at(w), b.at(w), c.at(w)}));
                q.setTransform(source.inverted() * target);
                q.drawImage(0, 0, sprite);
                q.resetTransform();
            };
            for (std::size_t i = 1; i < Rows; ++i)
                for (std::size_t j = 1; j < Columns; ++j) {
                    patch(seams[i - 1][j - 1], seams[i - 1][j], seams[i][j]);
                    patch(seams[i - 1][j - 1], seams[i][j], seams[i][j - 1]);
                }
            q.end();
            return cloth;
        };

        const double tint = ease((w - .27) / .46);
        if (tint == 0 || tint == 1) {
            p.drawImage(0, 0, tint ? panel(b, true) : panel(a, false));
        } else {
            auto cloth = panel(a, false);
            QPainter q(&cloth);
            q.setCompositionMode(QPainter::CompositionMode_Source);
            q.setOpacity(tint);
            q.drawImage(0, 0, panel(b, true));
            q.end();
            // Preserve antialiasing but avoid a translucent fringe on a fold.
            for (int y = 130; y < cloth.height(); ++y) {
                auto row = reinterpret_cast<QRgb *>(cloth.scanLine(y));
                for (int x = 0; x < cloth.width(); ++x) {
                    const int alpha = qAlpha(row[x]);
                    if (alpha == 255 || alpha == 0)
                        continue;
                    const auto rgb = qUnpremultiply(row[x]);
                    const int coverage = qRound(255 * ease((alpha - 79) / 97.));
                    row[x] = qPremultiply(qRgba(qRed(rgb), qGreen(rgb), qBlue(rgb), coverage));
                }
            }
            p.drawImage(0, 0, cloth);
        }
    }

    void coat(QPainter &p, double w) const {
        static const Stitch seams[][9] = {
            {{{98, 123}, {40, 131}}, {{134, 123}, {83, 131}}, {{170, 123}, {117, 131}},
             {{205, 123}, {154, 131}}, {{221, 123}, {172, 131}}, {{237, 123}, {191, 131}},
             {{271, 123}, {231, 131}}, {{300, 123}, {258, 131}}, {{330, 123}, {289, 131}}},
            {{{98, 170}, {40, 169}}, {{134, 170}, {83, 169}}, {{170, 171}, {132, 169}},
             {{204, 171}, {154, 170}}, {{222, 171}, {172, 170}}, {{239, 171}, {191, 170}},
             {{269, 183}, {221, 173}}, {{303, 193}, {259, 175}}, {{330, 193}, {289, 175}}},
            {{{98, 194}, {40, 201}}, {{138, 195}, {88, 200}}, {{178, 192}, {124, 194}},
             {{191, 187}, {138, 190}}, {{224, 189}, {172, 188}}, {{255, 190}, {208, 191}},
             {{270, 197}, {226, 197}}, {{303, 213}, {254, 214}}, {{330, 214}, {289, 212}}},
            {{{98, 209}, {40, 223}}, {{138, 213}, {82, 236}}, {{175, 219}, {122, 227}},
             {{191, 211}, {134, 222}}, {{226, 207}, {173, 222}}, {{261, 211}, {215, 222}},
             {{274, 233}, {224, 235}}, {{298, 232}, {244, 239}}, {{330, 232}, {289, 235}}},
            {{{98, 235}, {40, 254}}, {{139, 235}, {84, 251}}, {{177, 231}, {118, 253}},
             {{201, 226}, {148, 243}}, {{232, 231}, {173, 251}}, {{258, 227}, {203, 244}},
             {{276, 245}, {216, 259}}, {{300, 246}, {245, 255}}, {{330, 248}, {289, 256}}},
            {{{98, 267}, {40, 286}}, {{145, 265}, {100, 279}}, {{185, 264}, {132, 288}},
             {{201, 267}, {145, 285}}, {{229, 266}, {169, 285}}, {{253, 269}, {189, 285}},
             {{269, 270}, {206, 286}}, {{299, 271}, {238, 285}}, {{330, 271}, {289, 285}}},
            {{{98, 300}, {40, 317}}, {{150, 300}, {109, 313}}, {{182, 298}, {132, 314}},
             {{200, 301}, {145, 315}}, {{222, 302}, {165, 317}}, {{252, 302}, {184, 318}},
             {{268, 299}, {200, 315}}, {{300, 311}, {238, 317}}, {{330, 311}, {289, 318}}},
            {{{98, 325}, {40, 344}}, {{139, 328}, {92, 341}}, {{172, 333}, {124, 350}},
             {{196, 331}, {143, 354}}, {{221, 331}, {167, 357}}, {{250, 333}, {185, 357}},
             {{272, 339}, {198, 354}}, {{300, 338}, {231, 343}}, {{330, 338}, {289, 340}}},
            {{{98, 354}, {40, 366}}, {{126, 352}, {81, 348}}, {{158, 365}, {114, 376}},
             {{193, 362}, {140, 378}}, {{221, 359}, {165, 378}}, {{250, 365}, {187, 380}},
             {{278, 375}, {203, 382}}, {{303, 362}, {230, 360}}, {{330, 362}, {289, 368}}},
            {{{98, 390}, {40, 399}}, {{126, 390}, {81, 399}}, {{158, 390}, {114, 399}},
             {{193, 390}, {140, 399}}, {{221, 390}, {165, 399}}, {{250, 390}, {187, 399}},
             {{278, 390}, {203, 399}}, {{303, 390}, {230, 399}}, {{330, 390}, {289, 399}}}
        };

        const auto left = P(110, 223) * (1 - w) + P(57, 239) * w;
        const auto right = P(317, 241) * (1 - w) + P(272, 244) * w;
        const auto line = [&](std::initializer_list<Stitch> points) {
            QPainterPath clip;
            clip.moveTo(left);
            for (auto point : points)
                clip.lineTo(point.at(w));
            clip.lineTo(right);
            clip.lineTo(362 - 53 * w, 204);
            clip.lineTo(362 - 53 * w, 100);
            clip.lineTo(38, 100);
            clip.closeSubpath();
            return clip;
        };
        p.save();
        p.setClipPath(line({{{122, 211}, {65, 228}},
                            {{142, 216}, {81, 237}},
                            {{155, 222}, {102, 244}},
                            {{147, 283}, {102, 289}},
                            {{139, 307}, {91, 307}},
                            {{135, 328}, {85, 322}},
                            {{126, 352}, {81, 348}},
                            {{158, 365}, {114, 376}},
                            {{182, 380}, {136, 390}},
                            {{278, 379}, {203, 386}},
                            {{303, 362}, {230, 360}},
                            {{300, 335}, {231, 340}},
                            {{308, 314}, {242, 320}},
                            {{302, 230}, {253, 242}},
                            {{308, 229}, {264, 234}}}),
                      Qt::IntersectClip);
        cloth(p, seams, w, a, b);
        p.restore();
    }

    // Dark lining, originally under the armpits, appears as each sleeve lifts.
    static void lining(QPainter &p, double w) {
        p.save();
        p.setBrush(QColor("#231629"));
        p.setPen(QPen(QColor("#160d1c"), 1.2, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        const auto point = [w](P a, P b) { return a * (1 - w) + b * w; };
        p.drawPolygon(QPolygonF{point({114, 219}, {61, 236}), point({120, 206}, {69, 220}),
                                point({166, 215}, {103, 235}), point({143, 248}, {103, 246})});
        p.drawPolygon(QPolygonF{
            point({136, 215}, {97, 235}), point({136, 258}, {94, 270}), point({125, 353}, {81, 347}),
            point({145, 366}, {90, 355}), point({182, 315}, {134, 329}), point({267, 317}, {185, 328}),
            point({291, 374}, {222, 365}), point({308, 333}, {245, 315}), point({311, 234}, {263, 234})});
        p.restore();
    }

    static void fingers(QPainter &p, bool left) {
        p.save();
        p.translate(left ? P(126, 405) : P(306, 410));
        p.scale(left ? 1 : -.81, 1);
        const QPen ink(QColor("#2b1520"), 1.3, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
        QLinearGradient skin(-5, -10, 29, 37);
        skin.setColorAt(0, QColor("#be604e"));
        skin.setColorAt(.32, QColor("#ffc4a6"));
        skin.setColorAt(.69, QColor("#ffd3ba"));
        skin.setColorAt(1, QColor("#c57259"));
        p.setBrush(skin);
        p.setPen(ink);
        QPainterPath hand;
        hand.moveTo(-13, 0);
        hand.quadTo(-5, 22, 3, 27);
        hand.lineTo(20, 39);
        hand.quadTo(25, 41, 25, 36);
        hand.quadTo(35, 42, 34, 34);
        hand.quadTo(43, 38, 41, 29);
        hand.quadTo(49, 32, 47, 24);
        hand.quadTo(43, 16, 27, 0);
        if (left) {
            hand.quadTo(32, 0, 40, 5);
            hand.quadTo(46, 10, 50, 5);
            hand.quadTo(50, 3, 44, -1);
            hand.lineTo(31, -10);
        } else {
            hand.quadTo(39, 11, 43, 6);
            hand.quadTo(44, 2, 24, -11);
        }
        hand.quadTo(22, -13, 8, -14);
        hand.lineTo(0, -14);
        hand.closeSubpath();
        p.drawPath(hand);
        p.setPen(QPen(QColor("#994e44"), 1.2, Qt::SolidLine, Qt::RoundCap));
        p.drawLine(25, 36, 13, 26);
        p.drawLine(34, 34, 18, 21);
        p.drawLine(41, 29, 26, 15);
        p.setPen(QPen(QColor("#fff0dd"), 1.7, Qt::SolidLine, Qt::RoundCap));
        p.drawLine(15, 24, 17, 26);
        p.drawLine(24, 19, 26, 21);
        if (left)
            p.drawLine(42, 2, 46, 4);
        else
            p.drawLine(36, 3, 39, 5);
        p.restore();
    }

    // The outer seams of the shorts are in world coordinates in steps.h.
    static void hipClip(QPainter &p, double w, bool left) {
        const auto rel = [=](P a, P b) { return (a * (1 - w) + b * w - P(135 + 93 * w, -17)) / scale; };
        const auto hip = left ? outline({{-60, 150},
                                         {420, 150},
                                         {420, 300},
                                         rel({349, 541}, {326, 578}),
                                         rel({338, 640}, {320, 610}),
                                         rel({324, 700}, {294, 660}),
                                         rel({305, 751}, {287, 724}),
                                         {-60, 550}})
                              : outline({{-60, 150},
                                         {480, 150},
                                         {480, 500},
                                         rel({636, 773}, {615, 744}),
                                         rel({630, 695}, {608, 690}),
                                         rel({628, 620}, {588, 625}),
                                         rel({626, 562}, {573, 558}),
                                         {-60, 300}});
        p.setClipPath(hip, Qt::IntersectClip);
    }

    // Each elbow is attached to its own shoulder. The projected wrist rotates
    // around that moving elbow, passing outside the hip before it goes behind.
    void arm(QPainter &p, double t, double w, bool left) const {
        const auto phase = [=](double start, double end) {
            return ease((t - start - (left ? .035 : 0)) / (end - start));
        };
        const auto start = left ? P(138, 226) : P(295, 242);
        const auto shoulder = start * (1 - w) + (left ? P(85, 242) : P(247, 246)) * w;
        const auto elbow = left ? P(92, 310) : P(325, 328);
        const double lift = phase(0, .17) - phase(.17, .48);
        const double open = phase(.04, .39), retreat = phase(.43, .80);
        const double theta = (left ? 16 : -17) * lift + (left ? -17 : 26) * phase(.47, .82);
        const double phi = (left ? 36 : -28) * open + (left ? -92 : 86) * retreat;
        QTransform upper;
        upper.translate(shoulder.x(), shoulder.y()).rotate(theta).translate(-start.x(), -start.y());
        const auto fulcrum = upper.map(elbow);
        p.save();
        if (t > .415)
            hipClip(p, w, left);
        p.save();
        const double clear = 65 * phase(.05, .24);
        if (left)
            p.setClipPath(outline({{0, 0},
                                   {350, 0},
                                   {331, 450 + clear},
                                   {146, 410 + clear},
                                   {79 + clear, 475},
                                   {0, 490}}),
                          Qt::IntersectClip);
        else
            p.setClipPath(outline({{450, 0},
                                   {0, 0},
                                   {0, 460},
                                   {273, 420 + clear},
                                   {296, 410 + clear},
                                   {328 - clear, 464},
                                   {450, 490}}),
                          Qt::IntersectClip);
        p.translate(fulcrum);
        p.rotate(phi);
        p.translate(-elbow);
        fingers(p, left);
        p.restore();
        p.translate(fulcrum);
        p.rotate(phi);
        p.translate(-elbow);
        const auto forearm = left ? outline({{28, 303},
                                             {92, 309},
                                             {128, 324},
                                             {129, 336},
                                             {126, 351},
                                             {137, 362},
                                             {139, 392},
                                             {131, 394},
                                             {124, 398},
                                             {118, 404},
                                             {113, 410},
                                             {110, 424},
                                             {35, 450}})
                                  : outline({{300, 327},
                                             {320, 331},
                                             {358, 344},
                                             {380, 340},
                                             {380, 447},
                                             {265, 447},
                                             {295, 372},
                                             {302, 360}});
        p.setPen(Qt::NoPen);
        p.setBrush(QColor("#26192e"));
        p.drawEllipse(elbow, left ? 34 : 26, left ? 26 : 22);
        if (left) {
            p.drawEllipse(QRectF(91, 304, 38, 36));
            p.drawEllipse(QRectF(101, 393, 17, 28));
            p.setBrush(QColor("#eddbde"));
            p.drawPolygon(QPolygonF{{78, 288}, {90, 290}, {96, 316}, {84, 317}});
        }
        p.setClipPath(forearm, Qt::IntersectClip);
        if (!left)
            p.setClipPath(outline({{275, 292},
                                   {391, 292},
                                   {389, 440},
                                   {310, 440},
                                   {312, 412},
                                   {310, 404},
                                   {303, 398},
                                   {296, 396},
                                   {289, 398},
                                   {273, 392}}),
                          Qt::IntersectClip);
        p.drawImage(0, 0, a);
        p.restore();

        p.save();
        p.setTransform(upper, true);
        if (!left) {
            p.setPen(QPen(QColor("#120c18"), 1.2));
            QLinearGradient lining(279, 276, 307, 265);
            lining.setColorAt(0, QColor("#180d1d"));
            lining.setColorAt(1, QColor("#422e46"));
            p.setBrush(lining);
            p.drawPolygon(
                QPolygonF{{285, 224}, {310, 222}, {308, 242}, {325, 323}, {299, 335}, {287, 270}});
            p.setPen(QPen(QColor("#201026"), 1.3));
            p.drawLine(301, 286, 304, 248);
        }
        const auto sleeve = left ? outline({{25, 275},
                                            {108, 226},
                                            {116, 216},
                                            {122, 209},
                                            {155, 220},
                                            {149, 263},
                                            {142, 286},
                                            {129, 306},
                                            {126, 326},
                                            {95, 310},
                                            {55, 305},
                                            {25, 305}})
                                 : outline({{301, 230},
                                            {311, 229},
                                            {365, 314},
                                            {359, 343},
                                            {333, 337},
                                            {321, 330},
                                            {301, 330},
                                            {307, 311},
                                            {303, 261}});
        p.setClipPath(sleeve, Qt::IntersectClip);
        p.drawImage(0, 0, a);
        p.restore();
    }

    // Once the wrists pass behind the hips the only remaining movement is
    // the compression of each sleeve, including its stripe and cargo pocket.
    void tuck(QPainter &p, double w) const {
        static const Stitch folds[][9] = {
            {{{0, 204}, {0, 204}}, {{55, 213}, {56, 213}}, {{94, 213}, {82, 213}},
             {{125, 213}, {117, 213}}, {{210, 213}, {191, 213}}, {{240, 213}, {225, 213}},
             {{263, 213}, {249, 213}}, {{280, 213}, {266, 213}}, {{320, 204}, {320, 204}}},
            {{{0, 249}, {0, 258}}, {{66, 246}, {58, 244}}, {{88, 246}, {77, 245}},
             {{116, 247}, {102, 249}}, {{216, 250}, {223, 251}}, {{238, 249}, {231, 249}},
             {{260, 250}, {245, 250}}, {{278, 252}, {266, 249}}, {{320, 258}, {320, 258}}},
            {{{0, 268}, {0, 262}}, {{54, 265}, {52, 260}}, {{80, 270}, {72, 277}},
             {{113, 278}, {102, 281}}, {{216, 275}, {224, 276}}, {{240, 280}, {233, 281}},
             {{260, 280}, {247, 289}}, {{281, 280}, {269, 269}}, {{320, 280}, {320, 269}}},
            {{{0, 290}, {0, 290}}, {{34, 289}, {38, 287}}, {{66, 291}, {60, 304}},
             {{105, 301}, {102, 303}}, {{216, 302}, {220, 310}}, {{237, 302}, {232, 308}},
             {{267, 306}, {251, 311}}, {{291, 310}, {274, 301}}, {{320, 310}, {320, 301}}},
            {{{0, 321}, {0, 320}}, {{24, 321}, {39, 320}}, {{60, 324}, {70, 326}},
             {{101, 327}, {91, 320}}, {{215, 330}, {224, 328}}, {{233, 331}, {229, 336}},
             {{264, 338}, {242, 341}}, {{289, 342}, {263, 326}}, {{320, 343}, {320, 329}}},
            {{{0, 354}, {0, 345}}, {{32, 347}, {43, 344}}, {{69, 345}, {76, 346}},
             {{111, 354}, {90, 351}}, {{212, 350}, {209, 355}}, {{237, 350}, {225, 360}},
             {{267, 357}, {250, 354}}, {{279, 355}, {252, 343}}, {{320, 357}, {320, 353}}},
            {{{0, 395}, {0, 370}}, {{44, 385}, {54, 364}}, {{66, 401}, {63, 373}},
             {{109, 397}, {92, 376}}, {{212, 394}, {200, 379}}, {{248, 398}, {223, 381}},
             {{268, 392}, {229, 375}}, {{285, 399}, {258, 379}}, {{320, 399}, {320, 380}}},
            {{{0, 410}, {0, 396}}, {{44, 410}, {54, 396}}, {{66, 410}, {63, 396}},
             {{109, 410}, {92, 396}}, {{212, 410}, {200, 396}}, {{248, 410}, {223, 396}},
             {{268, 410}, {229, 396}}, {{285, 410}, {258, 396}}, {{320, 410}, {320, 396}}}
        };

        QImage sleeves(340, 410, QImage::Format_ARGB32_Premultiplied);
        sleeves.fill(Qt::transparent);
        QPainter rig(&sleeves);
        rig.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
        arm(rig, tuckStart, ease(tuckStart), true);
        arm(rig, tuckStart, ease(tuckStart), false);
        rig.end();
        QImage back(sleeves.size(), sleeves.format());
        back.fill(Qt::transparent);
        QPainter folded(&back);
        folded.setRenderHint(QPainter::Antialiasing);
        folded.setClipPath(outline({{0, 228}, {117, 228}, {99, 312}, {91, 361}, {72, 390}, {0, 390}}) +
                           outline({{219, 237}, {300, 218}, {300, 391}, {212, 391}}));
        folded.drawImage(0, 0, b);
        folded.end();
        cloth(p, folds, (w - ease(tuckStart)) / (1 - ease(tuckStart)), sleeves, back);
    }
};
} // namespace pockets

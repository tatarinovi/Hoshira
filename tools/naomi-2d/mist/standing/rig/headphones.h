#pragma once

#include "motion.h"
#include <QPainterPath>

namespace mist {
struct Headphones {
    explicit Headphones(const QString &dir) : Headphones(extract(dir)) {}

    Point cup(const Pose &pose, double t, int side) const {
        return move(pose,t,{512.+92*side,248});
    }

    void draw(QImage &out, const Pose &pose, double t, bool wire) const {
        if (t<=.15) return;
        std::vector<Point> xy;
        xy.reserve(mesh.uv.size());
        for (auto v:mesh.uv) {
            auto q=move(pose,t,v);
            if (!(q.x>=0 && q.y>=0 && q.x<out.width() && q.y<out.height()))
                throw std::runtime_error("Наушники вышли за холст");
            xy.push_back(q);
        }
        // Тени на волосах и пара прядей поверх чашек появляются только в
        // момент контакта. Обе текстуры имеют одну развёртку и одну сетку.
        unsigned seat=unsigned(256*smooth(.710,.735,t)+.5);
        unsigned opacity=unsigned(256*smooth(.15,.23,t)+.5);
        if (seat==256 || (seat==0 && opacity==256))
            mesh.paint(out,seat?mesh.texture:free,xy);
        else {
            auto image=clearImage(free.size());
            for (int y=0;y<free.height();++y) {
                auto p=reinterpret_cast<QRgb *>(image.scanLine(y));
                auto a=reinterpret_cast<const QRgb *>(free.constScanLine(y));
                auto b=reinterpret_cast<const QRgb *>(mesh.texture.constScanLine(y));
                for (int x=0;x<free.width();++x)
                    p[x]=interpolate(0,interpolate(a[x],b[x],seat),opacity);
            }
            mesh.paint(out,image,xy);
        }
        if (wire) {
            QPainter painter(&out);
            painter.setPen(QPen(QColor(241,183,120,165),.7));
            mesh.wire(painter,xy);
        }
    }

private:
    struct Maps { QImage seated, moving; };
    Mesh mesh;
    QImage free;
    explicit Headphones(const Maps &maps) :
        mesh(maps.seated,QRect(390,96,241,202),4),
        free(maps.moving.copy(QRect(mesh.origin,mesh.texture.size()))) {}

    static Point move(const Pose &pose,double t,Point p) {
        Point seated=pose.vertex(Part::Portrait,p);
        if (t>=.735) return seated;
        double lift=smooth(.21,.62,t);
        double turn=smooth(.15,.21,t);
        double spread=19+28*smooth(.29,.585,t);
        Point waist=pose.vertex(Part::Torso,{511,779});
        Point top={515+pose.headOffset.x,177};
        Point center=mix(waist,top,lift);
        // Пружинящая дуга при разведении становится ниже. Сечения чашек
        // смещаются как целое, упругое поле ограничено дужкой над ними.
        double arc=std::atan2(p.x-512,std::max(0.,210-p.y));
        double dx=p.x-512+spread*std::sin(arc);
        double dy=p.y-248+spread*.65*std::cos(arc)*smooth(210,186,p.y);
        Point moving=center+Point{dx*(.38+.62*turn),dy+.105*dx*(1-turn)};
        return mix(moving,seated,smooth(.62,.735,t));
    }

    // Контур используется только как альфа-маска. Цвет и линии берутся
    // непосредственно из утверждённой версии headphones.png.
    static QPainterPath outline() {
        QPainterPath edge(QPointF(405,217));
        edge.lineTo(416.1,184);
        edge.cubicTo(414,183,415.4,180,416.1,178);
        edge.cubicTo(430,138,467,103.7,512,103.7);
        edge.cubicTo(557,103.7,594,138,608,179);
        edge.quadTo(610,183,609,186);
        edge.lineTo(616.6,215);
        edge.cubicTo(628,229,626,265,613,280);
        edge.cubicTo(598,296,582,291,584,254);
        edge.cubicTo(584,221,593,201,605,208);
        edge.lineTo(599.4,187);
        edge.lineTo(596.7,184);
        edge.cubicTo(581,143,551,116.8,512,116.8);
        edge.cubicTo(473,116.8,443,143,428.6,184);
        edge.lineTo(426.6,187);
        edge.lineTo(420.1,208.3);
        edge.cubicTo(438,201,443,234,441,256);
        edge.cubicTo(440,291,426,301,407,276);
        edge.cubicTo(398,262,395,232,405,217);
        edge.closeSubpath();
        return edge;
    }

    // На исходнике волосы проходят поверх мягких накладок. До посадки
    // продолжаем рисунок обивки поперечными срезами той же накладки.
    static QRgb pad(const QImage &art,int x,int y) {
        bool left=x<512;
        double u=left?x:1024-x;
        QRgb original=art.pixel(x,y);
        if (u<416 || u>444 || y<225 || y>286) return original;
        double row=std::clamp((y-235)/50.,0.,1.);
        double seam=430.-5.5*row*row;
        double edge=seam+11.5-2*row;
        double mask=smooth(224,235,y)*smooth(287,280,y)
                    *smooth(seam-2,seam+2,u);
        if (left)
            mask=std::max(mask,smooth(244,248,y)*smooth(253,250,y)*smooth(425,427,u));
        if (mask==0) return original;
        double sx=429+(u-seam)*10/(edge-seam);
        QRgb texture=sample(art,std::clamp(sx,424.,439.),232.);
        texture=interpolate(qRgb(0,0,0),texture,unsigned(256*(1-.25*row)));
        return interpolate(original,texture,unsigned(256*mask+.5));
    }

    static QRgb difference(QRgb base, QRgb target,int alpha) {
        // Минимальная непрозрачность, при которой исходный оттенок тени
        // воспроизводится в режиме source-over без копирования фона.
        if (base==target && alpha==0) return 0;
        auto required=[](int a,int b) {
            if (a==b) return 0;
            int range=b>a?255-a:a;
            return (255*std::abs(a-b)+range-1)/range;
        };
        int minimum=std::max({required(qRed(base),qRed(target)),required(qGreen(base),qGreen(target)),
                              required(qBlue(base),qBlue(target))});
        // Запас по альфе сдерживает насыщенность цветных краёв при повороте.
        alpha=std::max(alpha,std::min(255,minimum*3));
        unsigned f=255-alpha;
        QRgb back=interpolate(0,base,f+(f>>7));
        return qRgba(qRed(target)-qRed(back),qGreen(target)-qGreen(back),
                     qBlue(target)-qBlue(back),alpha);
    }
    static Maps extract(const QString &dir) {
        QImage base(dir+"/base.png");
        QImage art=QImage(dir+"/headphones.png").convertToFormat(format);
        if (base.size()!=QSize(Rig::width,Rig::height) || art.size()!=base.size())
            throw std::runtime_error("Не найдена пара Standing base.png и headphones.png");
        Maps maps{clearImage(base.size()),clearImage(base.size())};
        QPainter mask(&maps.moving);
        mask.setRenderHint(QPainter::Antialiasing);
        mask.fillPath(outline(),Qt::white);
        mask.end();
        for (int y=96;y<298;++y) for (int x=390;x<631;++x) {
            int alpha=qAlpha(maps.moving.pixel(x,y));
            auto c=pad(art,x,y);
            maps.moving.setPixel(x,y,qPremultiply(qRgba(qRed(c),qGreen(c),qBlue(c),alpha)));
            maps.seated.setPixel(x,y,difference(base.pixel(x,y),art.pixel(x,y),alpha));
        }
        return maps;
    }
};
}

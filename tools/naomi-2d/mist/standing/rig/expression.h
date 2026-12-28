#pragma once

#include "mesh.h"

namespace mist {
// Локальные текстуры в исходных координатах Portrait. На выходе только
// изменённые зоны лица. Чёлка и пряди накладываются после деформации сетки.
class Expression {
    static constexpr int left=413, top=188;
    static QRect area() { return {left,top,204,140}; }
    QImage skin, brows, opened, half, shut, smile, flush;

    static unsigned weight(double x) { return unsigned(256*std::clamp(x,0.,1.)+.5); }
    static double square(double x) { return x*x; }
    static void put(QImage &layer, int x, int y, QRgb c, double opacity) {
        layer.setPixel(x-left,y-top,interpolate(0,c,weight(opacity)));
    }

    // Уголки почти неподвижны. Три линии верхних ресниц измерены на
    // исходных рисунках Standing. Нижняя граница века остаётся у радужки.
    void eyelids(QImage &layer, double amount) const {
        constexpr double middle=.52;
        const bool second=amount>middle;
        double t=second?(amount-middle)/(1-middle):amount/middle;
        for (int side : {-1,1}) {
            double cx=side<0 ? 478 : 557;
            for (int x=int(cx)-31;x<=int(cx)+31;++x) {
                double dx=(x-cx)*side/22;
                double arch=std::max(0.,1-dx*dx);
                double openLine=247-7.5*arch-.95*dx;
                double halfLine=248-1.1*arch-.8*dx;
                double closedLine=250.5+(side<0?4.7:3.3)*arch+.22*dx;
                double y0=second?halfLine:openLine;
                double y1=second?closedLine:halfLine;
                double line=y0+(y1-y0)*t;
                for (int y=224;y<264;++y) {
                    if (qAlpha(skin.pixel(x-left,y-top))!=255) continue;
                    double mask=smooth(227,232,y)*smooth(264,260,y)*smooth(31,24,std::abs(x-cx));
                    // Две монотонные проекции к одной линии. По обе стороны
                    // ресниц полоса толщиной 4 px движется без растяжения.
                    double f=std::min({1.,(y-224)/(line-226),(264-y)/(262-line)});
                    f*=smooth(1.27,.93,std::abs(dx));
                    auto a=sample(second?half:opened,x-left,y-top+(y0-line)*f);
                    auto b=sample(second?shut:half,x-left,y-top+(y1-line)*f);
                    QRgb c=interpolate(a,b,weight(smooth(0,1,t)));
                    // При опускании века блик и зрачок остаются на месте.
                    if (!second) {
                        double iris=smooth(2,5,y-line)*smooth(1.,.75,std::abs(dx));
                        c=interpolate(c,opened.pixel(x-left,y-top),weight(iris*smooth(1,.71,t)));
                    }
                    put(layer,x,y,c,mask);
                }
            }
        }
    }

    void eyebrows(QImage &layer, double t) const {
        for (int side : {-1,1}) {
            for (int x=side<0?448:529;x<=(side<0?510:584);++x) {
                double inner=side<0?smooth(454,505,x):smooth(581,535,x);
                double dy=t*(3.1-11.6*inner*inner);
                double dx=-side*1.7*inner*t;
                for (int y=202;y<231;++y) {
                    int u=x-left,v=y-top;
                    QRgb base=skin.pixel(u,v);
                    if (qAlpha(base)!=255) continue;
                    QRgb brow=sample(brows,u-dx,v-dy);
                    if (!qAlpha(brows.pixel(u,v)) && !qAlpha(brow)) continue;
                    auto c=brow+interpolate(0,base,weight(1-qAlpha(brow)/255.));
                    layer.setPixel(u,v,c);
                }
            }
        }
    }

    // Ширина губ и подъём уголков меняются вместе, обе текстуры
    // считываются вдоль общей кривой рта.
    void lips(QImage &layer, double t) const {
        for (int x=485;x<551;++x) {
            double d=(x-518+.5*t)/(17.5+4*t);
            double lift=4.2*std::min(1.,square(d));
            double line=308.8-t*lift;
            for (int y=293;y<=326;++y) {
                double f=std::min({1.,(y-293)/(line-294),(326-y)/(325-line)});
                double dx=(4*d-.5)*f;
                auto a=sample(opened,x-left-t*dx,y-top+t*lift*f);
                auto b=sample(smile,x-left+(1-t)*dx,y-top-(1-t)*lift*f);
                double w=smooth(32,26,std::abs(x-518))*smooth(293,300,y)*smooth(326,319,y);
                put(layer,x,y,interpolate(a,b,weight(smooth(0,1,t))),w);
            }
        }
    }

    // Румянец на отдельной прозрачной подложке в пределах кожи. Плотность
    // штрихов уменьшается у переносицы и у внешних краёв щёк.
    void makeFlush() {
        flush=clearImage(area().size());
        for (int y=254;y<304;++y) for (int x=448;x<586;++x) {
            if (qAlpha(skin.pixel(x-left,y-top))!=255) continue;
            double cx=x<517?479:554;
            double u=x-cx, v=y-273+u*(x<517?-.09:.09);
            double cheek=std::exp(-square(u/31)-square(v/14));
            double bridge=.35*std::exp(-square((x-517)/29.)-square((y-272)/11.));
            double marks=0;
            for (int i=-4;i<=4;++i) {
                double q=u+.55*v-i*4.6-.7*std::sin(5.*i);
                marks+=std::exp(-square(q/.72)-square((v+std::sin(4.*i))/4.7));
            }
            double opacity=(.36*(cheek+bridge)+.21*marks*cheek)
                *smooth(254,264,y)*smooth(304,291,y)*smooth(448,464,x)*smooth(586,571,x);
            put(flush,x,y,qRgb(245,83,92),opacity);
        }
    }

public:
    // В исходном выделении волос остались точки лица. При смещении
    // бровей и появлении румянца они выдают неподвижные светлые контуры.
    // Работаем только на копии с прямой альфой, до загрузки в сетку.
    static void cleanHair(QImage &layer, int layerIndex) {
        if (layerIndex<25 || layerIndex>28) return;
        if (layer.format()!=QImage::Format_ARGB32 || layer.size()!=QSize(1024,1920))
            throw std::runtime_error("Для очистки прядей нужен несжатый ARGB32");
        for (int y=201;y<=289;++y) for (int x=450;x<=580;++x) {
            QRgb c=layer.pixel(x,y);
            int a=qAlpha(c),g=qGreen(c);
            if (!a) continue;
            bool brow=y<=232 && ((x>=470 && x<=509) || (x>=531 && x<=569));
            if (layerIndex==28 && y>=224 && x>=535 && x<=557 && a<110)
                layer.setPixel(x,y,0);
            else if (brow && a<255 && g>=184)
                layer.setPixel(x,y,qRgba(qRed(c),g,qBlue(c),a/6));
            else if (layerIndex==25 && x>=454 && x<=474 && y>=232 && y<=246 &&
                     a==255 && g<105 && qAlpha(layer.pixel(x,y+2))<100)
                layer.setPixel(x,y,qRgba(qRed(c),g,qBlue(c),qAlpha(layer.pixel(x,y+1))<100?95:203));
            else if (layerIndex==28 && x>=476 && x<=517 && y>=251 &&
                     g>=158 && qRed(c)-g>33)
                layer.setPixel(x,y,qRgba(qRed(c),g,qBlue(c),a*std::max(0,193-g)/48));
        }
        if (layerIndex==27) {
            for (int x=578;x<=581;++x) for (int y=244;y<=247;++y)
                layer.setPixel(x,y,interpolate(layer.pixel(x,243),layer.pixel(x,248),
                                              weight((y-243)/5.)));
        }
    }

    Expression(const QString &dir, const QImage &bind) {
        auto read=[&](QString name) {
            QImage im(dir+"/"+name+".png");
            if (im.size()!=QSize(1024,1920))
                throw std::runtime_error(("Неверный холст "+name).toStdString());
            return im.copy(area()).convertToFormat(format);
        };
        skin=read("layers/14_Face");
        opened=skin;
        brows=clearImage(area().size());
        for (QString name : {"15_Sclera_L","16_Iris_L","17_Lashes_L","18_Brow_L",
                             "19_Sclera_R","20_Iris_R","21_Lashes_R","22_Brow_R",
                             "23_Nose","24_Mouth"}) {
            auto image=read("layers/"+name);
            QPainter(&opened).drawImage(0,0,image);
            if (name.contains("Brow")) QPainter(&brows).drawImage(0,0,image);
        }
        half=read("eyes-half");
        shut=read("eyes-closed");
        smile=read("smile");
        // На вариантах PNG уже есть волосы. Под прядями заменяем эти
        // пиксели чистой кожей, чтобы волосы не «отпечатывались» на веках.
        auto hair=clearImage(area().size());
        for (QString name : {"25_Fringe","26_Lock_L","27_Lock_R","28_Bang"})
            QPainter(&hair).drawImage(0,0,read("layers/"+name));
        for (int y=220;y<266;++y) for (int x=442;x<591;++x) {
            int u=x-left,v=y-top;
            double cover=0;
            for (int j=-1;j<=1;++j) for (int i=-1;i<=1;++i)
                cover=std::max(cover,qAlpha(hair.pixel(u+i,v+j))/255.);
            if (cover==0 && qAlpha(bind.pixel(x,y))==255) continue;
            for (auto *key:{&half,&shut})
                key->setPixel(u,v,interpolate(key->pixel(u,v),skin.pixel(u,v),
                                              weight(smooth(0,.35,cover))));
        }
        makeFlush();
    }

    QImage patch(double blink, double intensity) const {
        auto layer=clearImage(area().size());
        double t=std::clamp(intensity,0.,1.);
        // Монотонная кривая через фазы полуприкрытых и прищуренных глаз.
        // При интенсивности 0.35 и 0.70 закрытость равна 0.52 и 0.68.
        double close=t+t*(1-t)*(1.59-2.41*t);
        double amount=close+(1-close)*std::clamp(blink,0.,1.);
        if (amount>0) eyelids(layer,amount);
        if (t>0) {
            eyebrows(layer,smooth(.01,.94,t));
            lips(layer,1-std::pow(1-t,3.8));
            QPainter p(&layer);
            p.setOpacity(smooth(.03,.99,t));
            p.drawImage(0,0,flush);
        }
        return layer;
    }
};
}

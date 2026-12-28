#include "reach.h"
#include "expression.h"
#include "edges.h"
#include "demo.h"
#include <cstring>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QCryptographicHash>
#include <QTextStream>

using namespace mist;

namespace {
QByteArray readFile(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) throw std::runtime_error(path.toStdString());
    return f.readAll();
}

QImage readImage(const QString &path) {
    QImage im(path);
    if (im.size()!=QSize(Rig::width,Rig::height))
        throw std::runtime_error(("Неверный холст " + path).toStdString());
    return im;
}

void save(const QImage &im, const QString &path) {
    if (!im.save(path)) throw std::runtime_error(("Ошибка записи " + path).toStdString());
}

struct Surface {
    Part id;
    Mesh mesh;
    Surface(Part part, const QImage &canvas, QRect r, int step):id(part),mesh(canvas,r,step) {}

    std::vector<Point> deform(const Pose &pose) const {
        std::vector<Point> points;
        points.reserve(mesh.uv.size());
        for (auto v:mesh.uv) {
            auto p=pose.vertex(id,v);
            if (!(p.x>=0 && p.x<Rig::width && p.y>=0 && p.y<Rig::height))
                throw std::runtime_error("Вершина оказалась за пределами холста");
            points.push_back(p);
        }
        return points;
    }
};
}

struct Rig::Data {
    Setup setup;
    std::vector<Surface> surfaces;
    QImage bind;
    std::unique_ptr<Expression> expression;
    Headphones phones;
    std::array<std::unique_ptr<Sleeves>,2> sleeves;
    const Mesh &surface(Part id) const {
        return surfaces.at(size_t(id)).mesh;
    }
    QString source;
    explicit Data(const QString &dir, const QJsonObject &spec)
        : setup(Anchors(spec),QJsonDocument::fromJson(readFile(dir+"/rig/idle.json")).object()),
          bind(clearImage({width,height})),phones(dir),source(dir) {
        auto meta=QJsonDocument::fromJson(readFile(dir+"/layers.json")).object();
        auto list=meta["layers"].toArray();
        auto sha=QCryptographicHash::hash(readFile(dir+"/base.png"),QCryptographicHash::Sha256);
        if (spec["version"]!=1 || list.size()!=31 || meta["order"]!="back-to-front"
            || meta["pose"]!="standing" || meta["size"].toArray()!=QJsonArray{width,height}
            || meta["inputSha256"].toString().toLatin1()!=sha.toHex())
            throw std::runtime_error("Нужны утверждённые слои Standing этапа 4");
        // Следы контура блузки в маске косы. Возвращаем их на ткань
        // до привязки, не меняя ни один исходный PNG.
        auto braid=readImage(dir+"/layers/29_Braid.png").convertToFormat(format);
        auto trim=clearImage(bind.size());
        for (int y=473;y<661;++y) for (int x=514;x<668;++x) {
            if ((y>=605 && x>=624) || (y>=490 && x<528) || (y>=649 && x>599)) {
                trim.setPixel(x,y,braid.pixel(x,y));
                braid.setPixel(x,y,0);
            }
        }
        int n=0;
        for (auto item:spec["surfaces"].toArray()) {
            auto group=item.toArray();
            if (group.size()<3 || group[1].toInt()<3 || group[1].toInt()>48)
                throw std::runtime_error("Неверная сетка");
            auto id=names.indexOf(group[0].toString());
            if (id!=int(surfaces.size())) throw std::runtime_error("Неизвестная поверхность");
            QImage canvas=clearImage(bind.size());
            QRect bounds;
            for (int j=2;j<group.size();++j) {
                if (n>=list.size()) throw std::runtime_error("Лишний слой");
                auto record=list[n].toObject();
                auto box=record["bounds"].toArray();
                if (record["name"]!=group[j] || n!=record["index"].toInt(-1) || box.size()!=4)
                    throw std::runtime_error("Нарушен порядок слоёв");
                QRect r(box[0].toInt(),box[1].toInt(),box[2].toInt()-box[0].toInt(),
                        box[3].toInt()-box[1].toInt());
                QImage layer=readImage(dir+"/"+record["file"].toString());
                if (r.isEmpty() || !layer.rect().contains(r) || !layer.hasAlphaChannel())
                    throw std::runtime_error("Неверные границы или прозрачность слоя");
                if (n>=25 && n<=28) {
                    layer=layer.convertToFormat(QImage::Format_ARGB32);
                    Expression::cleanHair(layer,n);
                }
                if (record["name"]=="Braid") layer=braid;
                if (record["name"]=="Torso") QPainter(&layer).drawImage(0,0,trim);
                layer=layer.convertToFormat(QImage::Format_ARGB32);
                // Подложка #cececf в просветах между прядями и под руками.
                // Не трогаем цвет линий, подавляем остаточный холодный ореол.
                for (int y=r.top();y<=r.bottom();++y) for (int x=r.left();x<=r.right();++x) {
                    auto c=layer.pixel(x,y);
                    if (n==10) {
                        if (c==0xffcececf && !(x>=410 && x<=465 && y>=425 && y<=500)) {
                            layer.setPixel(x,y,0);
                            continue;
                        }
                        // Под руками оставались короткие участки контура локтя.
                        if (y>=472 && y<=603) {
                            double left=388+12*smooth(545,599,y);
                            double right=y<508 ? 639-6.1*smooth(465,500,y) :
                                      637-14.5*smooth(549,595,y);
                            double f=smooth(right+1.5,right-.5,x);
                            if (y>=530 && y<590) f*=smooth(left-2,left,x);
                            if (f<1.) layer.setPixel(x,y,qRgba(qRed(c),qGreen(c),qBlue(c),qRound(f*qAlpha(c))));
                        }
                        continue;
                    }
                    if (c==0xffcececf || (qAlpha(c)>0 && qAlpha(c)<67
                         && qBlue(c)>qRed(c)+4 && y<1030))
                        layer.setPixel(x,y,0);
                    else if (n==0 && qRed(c)>145 && qRed(c)-qBlue(c)<12 &&
                             (x<447 || x>583 || y<153 || y>=349)) {
                        // Нейтральная примесь фона на внешних волосках.
                        double f=smooth(-3,12,qRed(c)-qBlue(c));
                        layer.setPixel(x,y,qRgba(qRed(c),qGreen(c),qBlue(c),qRound(f*qAlpha(c))));
                    } else if (n==11 && x>=496 && x<=526 && y>=1036 && qRed(c)>119)
                        layer.setPixel(x,y,0);
                }
                refineEdges(layer,n);
                QPainter(&bind).drawImage(r,layer,r);
                QPainter(&canvas).drawImage(r,layer,r);
                bounds|=r;
                ++n;
            }
            if (Part(id)==Part::ArmLeft || Part(id)==Part::ArmRight) {
                bool right=Part(id)==Part::ArmRight;
                sleeves[right]=std::make_unique<Sleeves>(canvas,bounds,
                    right?setup.elbowR:setup.elbowL,
                    right?setup.wristR:setup.wristL);
            }
            surfaces.emplace_back(Part(id),canvas,bounds,group[1].toInt());
        }
        if (n!=list.size()) throw std::runtime_error("Есть непривязанные слои");
        expression=std::make_unique<Expression>(dir,bind);
        protectJoints();
    }

    // Двух- и трёхпиксельный припуск под непрозрачной соседней деталью.
    // Та же UV-сетка несёт скрытый край и его собственный цвет.
    void protectJoints() {
        QImage cover=clearImage(bind.size());
        for (auto it=surfaces.rbegin();it!=surfaces.rend();++it) {
            auto &m=it->mesh;
            auto &tex=m.texture;
            QRect patch;
            switch (it->id) {
            case Part::HairBack: patch=QRect(440,298,222,102); break;
            case Part::Neck: patch=QRect(442,300,150,128); break;
            case Part::ArmLeft: patch=QRect(340,398,80,219); break;
            case Part::ArmRight: patch=QRect(605,399,80,219); break;
            case Part::Braid: patch=QRect(523,350,158,99); break;
            case Part::Torso: patch=QRect(500,350,165,146); break;
            default: break;
            }
            if (!patch.isEmpty()) {
                patch=patch.translated(-m.origin).intersected(tex.rect());
                for (int step=0;step<3;++step) {
                    const QImage previous=tex;
                    for (int y=patch.top();y<=patch.bottom();++y) {
                        for (int x=patch.left();x<=patch.right();++x) {
                            if (qAlpha(previous.pixel(x,y))==255 ||
                                qAlpha(cover.pixel(m.origin+QPoint(x,y)))<255) continue;
                            for (auto d:{QPoint(0,-1), QPoint(-1,0), QPoint(0,1), QPoint(1,0)}) {
                                QPoint q=QPoint(x,y)+d;
                                if (previous.valid(q) && qAlpha(previous.pixel(q))==255) {
                                    tex.setPixel(x,y,previous.pixel(q));
                                    break;
                                }
                            }
                        }
                    }
                }
            }
            QPainter(&cover).drawImage(m.origin,tex);
        }
    }

};

Rig::Rig(const QString &dir)
    :data(std::make_shared<Data>(dir,QJsonDocument::fromJson(
        readFile(dir+"/rig/rig.json")).object())) {}

QPointF Rig::crown(double time, const Controls &controls) const {
    return Pose(data->setup,time,controls).vertex(Part::Portrait,{514,170}).qt();
}

QImage Rig::draw(double time, const Controls &controls, bool wire) const {
    Pose pose(data->setup,time,controls);
    QImage out=clearImage({width,height});
    const double t=controls.headphones;
    const bool reach=t>0 && t<1;
    const Reach hands[]={{pose,data->phones,t,-1},{pose,data->phones,t,1}};
    for (auto &surface:data->surfaces) {
        if (reach && (surface.id==Part::HandLeft || surface.id==Part::HandRight)) continue;
        if (reach && (surface.id==Part::ArmLeft || surface.id==Part::ArmRight)) {
            int side=surface.id==Part::ArmRight;
            const auto &hand=hands[side];
            const auto &arm=*data->sleeves[side];
            Sleeves::draw(out,*arm.upper,[&](Point v){return hand.segment(v,false);},wire);
            continue;
        }
        const auto &m=surface.mesh;
        auto vertices=surface.deform(pose);
        if (surface.id==Part::Portrait && (pose.eyelid>0 || controls.reaction>0)) {
            QImage face=m.texture;
            auto patch=data->expression->patch(pose.eyelid,controls.reaction);
            QPainter(&face).drawImage(QPoint(413,188)-m.origin,patch);
            m.paint(out,face,vertices);
        } else m.paint(out,m.texture,vertices);
        if (wire) {
            QPainter p(&out);
            p.setRenderHint(QPainter::Antialiasing);
            p.setPen(QPen(QColor(48,225,199,124),.65));
            m.wire(p,vertices);
        }
    }
    data->phones.draw(out,pose,t,wire);
    if (reach) {
        for (int side:{0,1}) {
            const auto &hand=hands[side];
            const auto &arm=*data->sleeves[side];
            Sleeves::draw(out,*arm.lower,[&](Point v){return hand.segment(v,true);},wire);
            Sleeves::draw(out,data->surface(hand.hand),[&](Point v){return hand.palm(v);},wire);
            if (!wire) {
                Sleeves::outline(out,hand.elbow,40,hand.grip);
                Sleeves::outline(out,hand.wrist,26,hand.grip);
                Sleeves::outline(out,hand.shoulder,57,hand.grip*.70);
            }
        }
    }
    if (wire) {
        QPainter p(&out);
        p.setRenderHint(QPainter::Antialiasing);
        const auto &s=data->setup;
        p.setBrush(QColor(255,209,111)); p.setPen(QPen(QColor(25,41,57),1.5));
        using enum Part;
        for (Point pt:{pose.vertex(Torso,s.waist),pose.vertex(Neck,s.neck),pose.vertex(Portrait,s.head),
                      pose.vertex(Bow,s.ribbon),pose.vertex(ArmLeft,s.shoulderL),pose.vertex(ArmRight,s.shoulderR),
                      hands[0].elbow,hands[1].elbow,hands[0].wrist,hands[1].wrist,
                      pose.vertex(LegLeft,s.kneeL),pose.vertex(LegRight,s.kneeR),s.ankleL,s.ankleR})
            p.drawEllipse(pt.qt(),5,5);
    }
    return out;
}

void Rig::check(const QString &out, bool animate) const {
    QTextStream log(stdout);
    auto rest=draw(0,{0,0,0,0,0,0,0,0});
    save(rest,out+"/rest.png");
    int delta=0, changed=0;
    for (int y=0;y<height;y++) for (int x=0;x<width;x++) {
        QRgb a=data->bind.pixel(x,y), b=rest.pixel(x,y);
        if (a!=b) ++changed;
        for (int c:{0,8,16,24})
            delta=std::max(delta,std::abs(int((a>>c)&255)-int((b>>c)&255)));
    }
    log<<"rest: changed="<<changed<<" max="<<delta<<Qt::endl;
    if (delta>3) throw std::runtime_error("Сборка сеток не совпадает с исходными слоями");
    auto base=readImage(data->source+"/base.png");
    QImage pair(2*width,height,format);
    pair.fill(qRgb(206,206,207));
    QPainter(&pair).drawImage(0,0,base);
    QPainter(&pair).drawImage(width,0,rest);
    save(pair,out+"/bind.png");
    auto face=clearImage({720,360});
    for (int j=0;j<2;++j) QPainter(&face).drawImage(360*j,0,pair,337+width*j,50,360,360);
    save(face.scaledToWidth(1440,Qt::SmoothTransformation),out+"/bind-face.png");
    save(pair.scaledToHeight(860,Qt::SmoothTransformation),out+"/bind-full.png");
    if (!animate) return;
    if (draw(0,{})!=draw(seconds,{})) throw std::runtime_error("Не замкнут период движения");
    // Собираем только внутренние точки на стыках. Отступ нужен, чтобы
    // не считать промежутки между прядями разрывами маски.
    struct Joint {
        const char *name;
        QRect rect;
        Part anchor;
        int inset;
        std::vector<Point> probes{};
        int worst=255, hits=0;
        QPoint worstAt{};
    };
    using enum Part;
    std::vector<Joint> joints{
        {"neck",{472,301,80,103}, Neck,10},
        {"shoulders",{324,416,374,158}, Torso,6},
        {"ribbon",{560,359,78,43}, Bow,6},
        {"face",{440,158,148,174}, Portrait,6},
        {"braid",{535,424,96,226}, Torso,10},
        {"wristL",{260,892,53,43}, HandLeft,4},
        {"wristR",{708,892,53,43}, HandRight,4},
        {"waist",{393,685,231,96}, Skirt,5},
        {"hem",{325,969,366,87}, Skirt,10},
        {"kneeL",{380,1177,117,129}, LegLeft,4},
        {"kneeR",{523,1177,130,129}, LegRight,4}
    };
    int triangleCount=0;
    for (auto &surface:data->surfaces) triangleCount+=int(surface.mesh.triangles.size());
    log<<"meshes="<<data->surfaces.size()<<" triangles="<<triangleCount<<Qt::endl;
    for (auto &j:joints) {
        for (int y=j.rect.top();y<=j.rect.bottom();y+=2) for (int x=j.rect.left();x<=j.rect.right();x+=2) {
            bool interior=true;
            for (int b=-j.inset;b<=j.inset&&interior;++b) {
                auto p=reinterpret_cast<const QRgb*>(rest.constScanLine(y+b));
                for (int a=-j.inset;a<=j.inset;++a) if (qAlpha(p[x+a])<253) {
                    interior=false;
                    break;
                }
            }
            if (interior) j.probes.push_back({double(x),double(y)});
        }
    }
    double minArea=2, maxArea=0;
    QImage heat=clearImage(rest.size());
    heat.fill(qRgb(17,24,34));
    QPainter(&heat).drawImage(0,0,rest);
    Interaction touch;
    double worstEye=0;
    for (int n=0;n<2*fps*seconds;++n) {
        double time=double(n%(fps*seconds))/fps;
        Controls c;
        if (n>=fps*seconds) {
            stroke(touch,time);
            touch.apply(c);
        }
        Pose pose(data->setup,time,c);
        QImage current=draw(time,c);
        if (std::memcmp(current.constScanLine(1655),rest.constScanLine(1655),
                        size_t(height-1655)*rest.bytesPerLine()))
            throw std::runtime_error("Сместились стопы");
        Point eyes=pose.vertex(Portrait,{554,247})-pose.vertex(Portrait,{481,247});
        worstEye=std::max(worstEye,std::abs(std::hypot(eyes.x,eyes.y)-73));
        for (auto &surface:data->surfaces) {
            auto pts=surface.deform(pose);
            for (auto [a,b,c]:surface.mesh.triangles) {
                auto &uv=surface.mesh.uv;
                double ratio=cross(pts[b]-pts[a],pts[c]-pts[a])/cross(uv[b]-uv[a],uv[c]-uv[a]);
                minArea=std::min(minArea,ratio);
                maxArea=std::max(maxArea,ratio);
            }
        }
        for (auto &j:joints) for (auto p:j.probes) {
            auto q=pose.vertex(j.anchor,p);
            int alpha=qAlpha(current.pixel(qRound(q.x),qRound(q.y)));
            if (alpha<j.worst) { j.worst=alpha; j.worstAt=p.qt().toPoint(); }
            if (alpha<248) {
                j.hits++;
                heat.setPixel(int(p.x),int(p.y),qRgb(255,0,0));
            }
        }
    }
    log<<"area ratio: "<<minArea<<".."<<maxArea<<Qt::endl;
    log<<"frames="<<2*fps*seconds<<" max eye distance deviation="<<worstEye
       <<" px, foot displacement=0, loop exact"<<Qt::endl;
    bool ok=worstEye<1.0 && minArea>.45 && maxArea<1.6;
    for (auto &j:joints) {
        log<<j.name<<" probes="<<j.probes.size()<<" min alpha="<<j.worst<<" at "
           <<j.worstAt.x()<<","<<j.worstAt.y()<<" samples <248="<<j.hits<<Qt::endl;
        ok=ok&&!j.probes.empty()&&j.hits==0;
    }
    // Одновременный ввод, оба направления траектории и мягкий возврат.
    // На каждом кадре проверяем круг внутри каждого подвижного сустава.
    int jointAlpha=255;
    double shortest=1000, longest=0;
    Interaction gesture;
    for (int n=0;n<fps*seconds;++n) {
        Controls c;
        double time=double(n)/fps;
        stroke(gesture,time);
        gesture.apply(c);
        c.headphones=wearing(time);
        auto current=draw(time,c);
        if (std::memcmp(current.constScanLine(1655),rest.constScanLine(1655),
                        size_t(height-1655)*rest.bytesPerLine()))
            throw std::runtime_error("Сместились стопы при поднятии рук");
        Pose pose(data->setup,time,c);
        for (int side:{-1,1}) {
            Reach hand(pose,data->phones,c.headphones,side);
            Point d=hand.wrist-hand.elbow;
            double length=std::hypot(d.x,d.y);
            shortest=std::min(shortest,length);
            longest=std::max(longest,length);
            auto probe=[&](Point p,int radius) {
                for (int y=-radius;y<=radius;y++) for (int x=-radius;x<=radius;x++) {
                    if (x*x+y*y>radius*radius) continue;
                    auto a=qAlpha(current.pixel(qRound(p.x)+x,qRound(p.y)+y));
                    jointAlpha=std::min(jointAlpha,a);
                }
            };
            probe(hand.shoulder,17);
            probe(hand.elbow,16);
            probe(hand.wrist,8);
        }
        if (n==fps*seconds-1 && current!=draw(time,{}))
            throw std::runtime_error("Поглаживание не завершилось");
    }
    log<<"simultaneous input: frames="<<fps*seconds<<" arm joint alpha="<<jointAlpha
       <<" projected forearm="<<shortest<<".."<<longest<<Qt::endl;
    ok=ok && jointAlpha>=248 && shortest>90 && longest<305;
    save(heat,out+"/seams.png");
    if (!ok) throw std::runtime_error("Проверь стыки в seams.png и площади треугольников");

}

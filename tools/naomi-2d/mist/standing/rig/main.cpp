#include "demo.h"
#include <QDir>
#include <QTextStream>

int main(int argc, char **argv) {
    try {
        if (argc<3) throw std::runtime_error("Используй run из каталога рига");
        const QString mode=argv[2];
        Rig rig(argv[1]);
        if (mode=="view") return showViewer(argc,argv,rig);
        if (argc<4) throw std::runtime_error("Требуется каталог вывода");
        QDir out(argv[3]);
        if (!out.mkpath(".")) throw std::runtime_error("Не удалось создать каталог");
        if (mode=="check" || mode=="bind") {
            rig.check(out.absolutePath(),mode=="check");
        } else if (mode=="render" || mode=="wire" || mode=="touch" || mode=="phones") {
            Interaction touch;
            int simulated=-1;
            auto frame=[&](int n) {
                if (n<0 || n>Rig::fps*Rig::seconds) throw std::runtime_error("Неверный номер кадра");
                auto path=out.filePath(QString("%1.png").arg(n,3,10,QChar('0')));
                double t=double(n)/Rig::fps;
                Controls c;
                if (mode=="touch") {
                    if (simulated>n) { touch=Interaction{}; simulated=-1; }
                    while (simulated<n) stroke(touch,double(++simulated)/Rig::fps);
                    touch.apply(c);
                } else if (mode=="phones") c.headphones=wearing(t);
                auto image=rig.draw(t,c,mode=="wire");
                if (!image.save(path)) throw std::runtime_error("Ошибка записи PNG");
            };
            if (argc==4) {
                for (int n=0;n<Rig::seconds*Rig::fps;++n) frame(n);
            } else {
                for (int a=4;a<argc;++a) {
                    bool ok;
                    int n=QString(argv[a]).toInt(&ok);
                    if (!ok) throw std::runtime_error("Ожидается номер кадра");
                    frame(n);
                }
            }
        } else throw std::runtime_error("Доступны view, bind, check, render, wire, touch, phones");
        return 0;
    } catch (const std::exception &e) {
        QTextStream(stderr)<<e.what()<<Qt::endl;
        return 1;
    }
}

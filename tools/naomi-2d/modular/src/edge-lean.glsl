// Вдоль X считаем расстояния от опоры в сторону стола. Сторона
// определяет знак поправки, сами текстуры берём из своих ракурсов.
vec2 pivotAt(vec2 p, vec2 joint, float angle) {
    float s=sin(angle), c=cos(angle);
    return joint+mat2(c,s,-s,c)*(p-joint);
}

// Ось щиколотки на текущей секции атласа. Та же кубическая интерполяция,
// что у сетки ноги, исключает дрейф опоры при повороте носка.
float ankleAt(float k) {
    float row=sector.x+912.-524.+.5;
    return .5*(pointAt(k,0.,row).x+pointAt(k,12.,row).x);
}
float ankle(float k, float t) {
    float a=ankleAt(k-1.), b=ankleAt(k), c=ankleAt(k+1.), d=ankleAt(k+2.);
    return mix(b,c,t)+.5*t*(1.-t)*((2.*b-a-c)*(1.-t)-(d-2.*c+b)*t);
}

vec2 leanPose(vec2 p, vec2 origin, float k, float t) {
    float side=support.x, yaw=support.y, relax=support.z, iris=max(0.,support.w);
    float shoulder=anchor.x, hip=anchor.y, head=anchor.z, contact=anchor.w;
    float y=origin.y;
    bool portrait=sector.y==1624.;
    bool leg=!portrait && sector.x>=1376.;
    bool arm=!portrait && (sector.x==512. || sector.x==944.);
    float drop=8.*relax+3.*sin(3.141593*contact);
    if(leg){
        // Подол и бедро имеют общую точку привязки. В колене две
        // касательные сходятся по дуге. Дальняя пятка отрывается от пола.
        float shin=clamp((y-604.)/308.,0.,1.);
        float thigh=(y-598.)/114., calf=(940.-y)/228.;
        float blend=max(0.,.34-abs(thigh-calf));
        float knee=clamp((min(thigh,calf)-blend*blend/1.36)/.915,0.,1.);
        float axis=210.+side*(stride.x-210.);
        float lock=(axis-ankle(k,t))*smoothstep(0.,.05,yaw);
        p.x+=mix(-side*hip,lock,shin)+side*stride.z*knee;
        p.y+=mix(drop,-stride.y,smoothstep(600.,915.,y));
        // На срезе 45° дальняя подошва приподнята на 6 единиц.
        // Компенсируем высоту проекции отдельно от подъёма при шаге.
        bool farLeg=sector.x==(side>0.?1904.:1376.);
        float floorY=farLeg ? 6.*smoothstep(.21,.32,yaw)*(1.-smoothstep(.53,.78,yaw))
                            : mix(3.,1.5,iris)*smoothstep(.67,.81,yaw);
        p.y+=floorY*smoothstep(803.,997.,y);
        if(farLeg) p.y-=12.*relax*knee;
        p=pivotAt(p,vec2(axis+side*94.,1035.),side*stride.w*smoothstep(727.,932.,y));
    }else if(portrait && (sector.x<784. || sector.x>=1280.)){
        // Кивок, взгляд на окно и ушки вращаются от собственных оснований.
        float arc=min(motion.x,8.-motion.x);
        float between=smoothstep(1.12,1.54,arc)*(1.-smoothstep(1.54,2.,arc));
        if(sector.x==224. || sector.x==320.){
            float dir=sector.x==224.?-1.:1.;
            // Над уходящим виском прижимаем основание дальнего ушка
            // к макушке, пока меняется форма чёлки.
            if(dir==side) p.y+=8.*between*smoothstep(31.,57.,y);
            float tip=1.-smoothstep(44.,87.,y);
            p.x+=dir*tip*contact*(2.6*sin(idle.x*1.7+dir)+12.*response.y);
            p.y+=tip*contact*(1.4*cos(idle.x*1.7+dir)+13.*response.y);
        }
        if(sector.x==0.){
            float x=(origin.x-210.)*side;
            // На переходе 45° → профиль силуэт носа проявляется
            // постепенно. В опорных ракурсах поправка равна нулю.
            float nose=smoothstep(128.,151.,y)*(1.-smoothstep(156.,177.,y));
            p.x-=side*11.*between*smoothstep(42.,76.,x)*nose;
            float lip=smoothstep(158.,165.,y)*(1.-smoothstep(168.,176.,y));
            p.y-=2.*response.z*lip*contact*(1.-smoothstep(3.,11.,abs(x-36.)));
        }
        p=pivotAt(p,vec2(210.,185.),side*response.x*contact);
        // Волосы могут заходить за границу монитора. Не выдвигаем шею
        // вперёд ради сохранения полного силуэта причёски.
        return p+vec2(head,drop);
    }else{
        // Единый небольшой наклон от плеч до таза, без излома в талии.
        float spine=mix(shoulder,hip,clamp((y-239.)/277.,0.,1.));
        float offset=mix(-side*head,spine,smoothstep(174.,238.,y));
        p+=vec2(-side*offset,drop);
        if(arm){
            bool nearArm=sector.x==(side>0.?512.:944.);
            if(nearArm){
                // Локоть остаётся у края, кисть идёт к карману.
                float elbow=smoothstep(263.,385.,y)*relax;
                float pull=mix(148.-offset,5.,iris);
                p.x-=side*elbow*pull;
                float bend=mix(.52,.075,iris)*relax;
                p=pivotAt(p,vec2(210.-side*(22.+offset+elbow*pull),378.+drop),
                    -side*bend*smoothstep(335.,418.,y));
                // Вначале приподнять запястье, затем опустить в карман.
                if(support.w==0.){
                    p.x-=side*13.*relax*smoothstep(392.,526.,y);
                    float reach=sin(3.141593*relax);
                    p.y-=68.*reach*smoothstep(253.,521.,y);
                    // Сменить глубину, когда кончики пальцев выше клапана.
                    // Дальше ладонь опускается за неподвижный шов кармана.
                    if(relax>.59) pocket=p.y-517.;
                }
            }else{
                p.x+=side*relax*mix(99.,22.,iris)*smoothstep(263.,552.,y);
            }
        }
    }
    // Упругая граница для рукавов и спины. Производная в месте
    // стыка равна единице, ни одна вершина не выходит за опору.
    float distance=210.+side*(p.x-210.);
    if(distance<8.) p.x+=side*(.5+7.5*exp((distance-8.)/7.5)-distance);
    return p;
}

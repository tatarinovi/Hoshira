// Bend the two segments in local UV space, then attach the whole upper
// body to a pendulum whose origin is the centre of the grip. All distances
// are in rig pixels. Left and right are screen directions.
vec2 axis(float side,float angle) {
    return vec2(side*sin(angle),cos(angle));
}
vec2 along(vec2 at, vec2 direction, vec2 uv, vec2 ref, vec2 initial) {
    vec2 d=uv-ref;
    return at+direction*dot(d,initial)+vec2(direction.y,-direction.x)*dot(d,vec2(initial.y,-initial.x));
}
vec2 reachArm(vec2 p, vec2 q, int part, float lift) {
    bool sleeve=part==13 || part==14;
    float side=(part==11 || part==13 || part==17) ? -1. : 1.;
    vec2 s=vec2(side<0. ? 241. : 396.,255.);
    vec2 e=vec2(side<0. ? 184. : 453.,361.);
    vec2 w=vec2(side<0. ? 105. : 531.,476.);
    vec2 shoulder=s-vec2(0.,20.*lift);
    float a=mix(.16,2.86,lift);
    float b=mix(.275,3.79,lift)+.28*sin(3.14159*lift);
    vec2 elbow=shoulder+123.*axis(side,a);
    vec2 wrist=elbow+140.*axis(side,b);
    float settle=smoothstep(.70,1.,lift);
    elbow=mix(elbow,vec2(320.+side*113.,115.),settle);
    wrist=mix(wrist,vec2(320.+side*28.,3.),settle);
    vec2 upper=normalize(elbow-shoulder);
    vec2 lower=normalize(wrist-elbow);
    vec2 r;
    if (part==17 || part==18) {
        r=wrist+spin(p-vec2(320.+side*28.,63.),vec2(0.),side*(3.79-b));
    } else if (sleeve) {
        vec2 cloth=axis(side,.213);
        float u=dot(p-s,cloth);
        float v=dot(p-s,vec2(cloth.y,-cloth.x));
        float lengthwise=u*(1.-.275*lift);
        vec2 seam=normalize(mix(upper,lower,smoothstep(34.,168.,lengthwise)*.78));
        r=shoulder+upper*min(120.,lengthwise)+lower*max(0.,lengthwise-120.);
        r+=vec2(seam.y,-seam.x)*v;
        r+=upper*(12.*lift);
        r+=seam*min(32.,max(0.,55.-u))*.4*lift;
        r.y+=lift*smoothstep(25.,178.,u)*(12.+v*side*.32);
    } else {
        vec2 forearm=normalize(w-e);
        float local=dot(p-e,forearm);
        vec2 up=along(elbow,upper,p,e,normalize(e-s));
        vec2 low=along(wrist,lower,p,w,forearm);
        // Tuck the bare shoulder into the socket as it rises past the ear.
        // Keep the same elbow and wrist anchors on every adjoining layer.
        if (region.w==1.)
            up-=vec2(side*15.-1.5,6.)*smoothstep(.57,.94,lift)*(1.-smoothstep(0.,85.,length(p-s)));
        if (region.w==4.) {
            // Shorten the projected fingers towards the thumb without
            // moving the wrist seam. The grip takes over at full curl.
            float curl=carry.w;
            float u=max(0.,dot(p-w,forearm));
            low-=lower*(.43*u*curl);
            low+=side*vec2(-lower.y,lower.x)*(8.*smoothstep(0.,36.,u)*curl);
        }
        r=mix(up,low,smoothstep(-26.,26.,local));
    }
    // Foreshorten the reach at the wrist, preserving the width of the palm.
    vec2 sweep=r;
    if (region.w==4. || part==17 || part==18)
        sweep=mix(sweep,wrist,.70*smoothstep(10.,36.,length(r-wrist)));
    r.x-=side*max(0.,abs(sweep.x-320.)-156.)*.47*sin(lift*3.14159);
    r.y+=smoothstep(0.,.65,lift)*(1.-smoothstep(.74,1.,lift))*45.*(1.-smoothstep(20.,120.,sweep.y));
    return mix(q,r,smoothstep(0.,.17,lift));
}

// Cups open outwards first. The headband passes behind the nape,
// emerging at the crown only after the cups reach the temples.
vec2 hinge(float side, float t, float bend) {
    float spread=smoothstep(0.,.55,bend);
    return vec2(320.+side*(99.+32.*spread-14.*bend),374.-bend*(7.+14.*t));
}
// Centre of the opening in the drawing. The front edge is 7-8 px
// above it along the local normal, the lining continues below.
vec2 cuffOrigin(float side) {
    return side<0. ? vec2(180.,493.) : vec2(463.,489.);
}
float gatherSleeve(float bend) {
    // Seat the elbow in the opening before the wrist passes in front.
    return 1.-pow(1.-bend,4.)*(1.-smoothstep(.19,.48,bend));
}
vec2 bell(vec2 p,vec2 q,float side,vec2 elbow,float bend) {
    vec2 mid=cuffOrigin(side);
    float u=dot(p-mid,vec2(side*.916,-.4));
    float v=dot(p-mid,vec2(side*.4,.916));
    float drop=smoothstep(295.,456.,p.y);
    float depth=mix(p.y-mid.y,v,drop);
    float rim=elbow.y-18.;
    // Preserve the shoulder, then rotate both faces on the same grid.
    // Keep the wide hem open under the elbow as the cloth gathers above.
    vec2 folded=vec2(mix(q.x,elbow.x+side*.94*u,drop),
                     rim+depth*(rim-226.)/(mid.y-226.)+
                     drop*(.12*u+max(0.,depth+11.)));
    // The inside seam stays stitched to the coat up to the flare.
    float seam=smoothstep(23.,54.,-side*(p.x-mid.x))*(1.-smoothstep(401.,460.,p.y));
    folded.x-=side*seam*max(0.,side*(folded.x-q.x));
    // Take up more length above the embroidery than across the petals.
    folded.y-=14.*smoothstep(-250.,-111.,depth)*(1.-smoothstep(-111.,-11.,depth));
    folded.y+=(q.y-p.y)*(1.-drop);
    q=mix(q,p,smoothstep(0.,.11,bend)*drop);
    return mix(q,folded,gatherSleeve(bend));
}
float opening(vec2 pos,float side,vec2 elbow,float bend) {
    float g=gatherSleeve(bend);
    vec2 front=mix(cuffOrigin(side)-vec2(side*.4,.916)*7.5,elbow-vec2(0.,18.),g);
    float u=(pos.x-front.x)*side/mix(.916,.94,g);
    float y=front.y+u*mix(-.4,.12,g)+.003*u*u;
    return mix(pos.y-y,32.,smoothstep(.41,.50,bend));
}
vec2 dress(vec2 p, vec2 q) {
    int part=int(region.z);
    float t=music.x, bend=music.y;
    if(part==21) {
        q.y+=41.*(1.-t)*(1.-smoothstep(28.,121.,p.y)*.4);
        return q;
    }
    if (part>=19 && part<=23) {
        float side=(part==19 || part==22) ? -1. : 1.;
        bool worn=part>=22;
        vec2 anchor=vec2(320.+side*(worn?68.:28.),worn?147.:264.);
        vec2 cup=vec2(320.+side*(28.+40.*t+18.*sin(3.14159*t)),264.-117.*t);
        vec2 v=p-anchor;
        v.x*=worn ? 1.+.57*(1.-t) : 1.-.38*t;
        if(!worn) v.y*=1.-.35*t*smoothstep(27.,58.,-v.y);
        return cup+v+(q-p);
    }
    if(bend<=0.) return q;
    if(part==13 || part==14) {
        float side=part==13 ? -1. : 1.;
        return bell(p,q,side,hinge(side,t,bend),bend);
    }
    if(part!=26 && part!=27 && part!=24 && part!=25 && part!=11 && part!=12) return q;
    float side=(part==11 || part==24 || part==26) ? -1. : 1.;
    vec2 e=vec2(side<0. ? 184. : 453.,361.);
    vec2 w=vec2(side<0. ? 105. : 531.,476.);
    vec2 elbow=hinge(side,t,bend);
    vec2 wrist=vec2(320.+side*(34.+35.*t+13.*sin(3.14159*t)),317.-112.*t);
    wrist+=vec2(13.*bodyPose.x-14.*pose.x,-6.*bodyPose.z+pose.y+side*69.*pose.x)*t;
    wrist=mix(vec2(320.+side*137.,508.),wrist,bend);
    // Project the wrist travelling towards the viewer before it rises.
    // A straight line through the projected elbow would collapse it.
    float arc=sin(bend*3.14159);
    wrist.x-=side*(7.+22.*t)*arc;
    wrist.y+=12.*arc;
    float angle=mix(-.14,3.14159-.28*(1.-t),smoothstep(.045,.97,bend));
    vec2 palm=axis(side,-angle);
    vec2 lower=normalize(wrist-elbow);
    // The relaxed and holding hands show opposite sides of the palm.
    // Roll them edge-on about the same wrist during the change of grip.
    float roll=smoothstep(.28,.46,bend)*(1.-smoothstep(.54,.74,bend));
    if(part==24 || part==25) {
        vec2 hand=p-vec2(320.+side*69.,205.);
        hand.x-=side*10.*roll*smoothstep(0.,36.,-hand.y);
        hand.x*=1.-.42*roll*smoothstep(14.,58.,-hand.y);
        hand.y*=1.-.26*arc;
        return wrist+spin(hand,vec2(0.),side*(angle-3.14159));
    }
    if(region.w==1. || region.w==2.) {
        vec2 shoulder=vec2(side<0. ? 241. : 396.,255.);
        vec2 aligned=along(elbow,normalize(elbow-shoulder),p,e,normalize(e-shoulder));
        return mix(q,aligned,smoothstep(254.,334.,p.y)*smoothstep(.01,.14,bend));
    }
    vec2 ref=normalize(w-e);
    vec2 v=p-w;
    // Match the tangent of the hand near the cuff. The foreshortened
    // forearm still spans the distance from elbow to wrist.
    float u=dot(v,ref);
    float crosswise=dot(v,vec2(ref.y,-ref.x));
    vec2 widthDir=normalize(mix(lower,palm,smoothstep(-32.,-6.,u)*.43));
    vec2 folded=wrist+(wrist-elbow)*u/140.+vec2(widthDir.y,-widthDir.x)*crosswise;
    if(region.w==3.) folded=wrist+widthDir*u+vec2(widthDir.y,-widthDir.x)*crosswise;
    if(region.w==4.) {
        float fingers=smoothstep(0.,38.,u)*(1.-.45*smoothstep(65.,92.,u));
        folded=along(wrist,palm,p,w,ref)-palm*(max(0.,u)*(.32*arc+.06*roll));
        folded-=vec2(palm.y,-palm.x)*side*(14.+side)*roll*fingers;
        vec2 across=vec2(palm.y,-palm.x);
        folded-=across*dot(folded-wrist,across)*.42*roll*smoothstep(14.,58.,u);
        folded+=palm*(2.*arc);
    }
    vec2 projected=mix(q,folded,smoothstep(0.,.15,bend));
    if(region.w==5.) cuffDistance=opening(projected,side,elbow,bend);
    return projected;
}

// Project the portrait, hair shell, torso and limbs at different depths.
// The neck and the inner edges of the shoulder caps share their seam.
vec2 projectTurn(vec2 p,vec2 q,int part,float yaw) {
    float x=q.x-320., y=q.y;
    float head=1.-smoothstep(180.,244.,y);
    float face=smoothstep(63.,122.,y)*(1.-smoothstep(186.,235.,y));
    float depth=43.-.0024*min(x*x,12300.);
    depth*=1.-.67*smoothstep(482.,672.,y);
    float skull=23.-.0028*min(x*x,6900.);
    if ((part>=1 && part<=9) || (part>=21 && part<=25)) {
        float portrait=(part==4 || part==7 || part==8) ? 0. : part==9 ? 31. : 22.;
        depth=skull+face*portrait*(1.-smoothstep(32.,88.,abs(x)));
    } else {
        if (part==16) depth+=9.;
        depth=mix(depth,skull+face*15.,head);
    }
    float projection=cos(yaw);
    // A skull is round in plan, so maintain its outer width on yaw.
    q.x=320.+x*mix(projection,1.,.68*head)+sin(yaw)*depth;
    q.y+=sin(yaw)*x*.041;
    return q;
}
vec2 transport(vec2 p,vec2 q) {
    int part=int(region.z);
    float lift=carry.x;
    float motion=carry.y*lift;
    if (lift>0.) {
        if ((part>=11 && part<=14) || part==17 || part==18)
            q=reachArm(p,q,part,lift);
        else {
            float cap=smoothstep(180.,235.,q.y)*(1.-smoothstep(239.,350.,q.y));
            q.y-=lift*cap*(7.+12.*smoothstep(24.,80.,abs(q.x-320.)));
            if(part==28) {
                float inset=10.*lift*smoothstep(242.,282.,p.y)+7.*smoothstep(.57,.94,lift);
                q.x-=clamp((q.x-320.)/48.,-1.,1.)*inset;
            }
            float leg=smoothstep(535.,944.,q.y);
            float side=clamp((q.x-320.)/38.,-1.,1.);
            q.x+=leg*lift*(side*7.+motion*15.);
            q.y-=leg*lift*(8.+side*motion*7.);
        }
        q.y+=60.*lift;
        q=vec2(320.,30.)+(q-vec2(320.,30.))*(1.-.06*lift);
    }
    float yaw=.51*carry.z-.31*motion*smoothstep(79.,234.,q.y);
    q=projectTurn(p,q,part,yaw);
    return spin(q,vec2(320.,30.),-.101*motion);
}

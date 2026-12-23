shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

// Shared, deliberately cheap stylized water. No screen read, volumetric
// renderer, environment sample or postprocess. Phase comes from the game
// director rather than TIME, so both players see the same jet/siphon state.
uniform int shape = 0; // 0 arc, 1 siphon, 2 splash crown, 3 ripple, 4 droplet
uniform vec4 tint : source_color = vec4(.19,.75,.93,.8);
uniform float opacity : hint_range(0.0,1.0) = .8;
uniform float phase_time = 0.0;
uniform bool sheath = false;
uniform vec3 origin_delta = vec3(0.0);
uniform vec3 target_delta = vec3(0.0,0.0,1.0);
uniform vec2 arc_range = vec2(0.0,1.0);
uniform float arc_h = 0.0;
uniform float width = .12;
varying float along;
varying float azimuth;
varying float end_mask;

void vertex() {
    float v = clamp(VERTEX.y+.5,0.0,1.0);
    along=v;
    azimuth=atan(VERTEX.z,VERTEX.x);
    end_mask=1.0;
    if(shape==0 || shape==1) {
        float u=mix(arc_range.x,arc_range.y,v);
        vec3 axis=normalize(target_delta-origin_delta+vec3(0.,4.*arc_h*(1.-2.*u),0.));
        vec3 ref=abs(axis.y)>.92?vec3(1.,0.,0.):vec3(0.,1.,0.);
        vec3 right=normalize(cross(axis,ref));
        vec3 across=normalize(cross(right,axis));
        vec3 p=mix(origin_delta,target_delta,u)+vec3(0.,4.*arc_h*u*(1.-u),0.);
        float irregularity=shape==1?1.0:.54;
        float wobble=1.+irregularity*(.12*sin(azimuth*3.+u*27.-phase_time*11.)+.08*sin(azimuth*5.-u*41.+phase_time*7.));
        float profile;
        if(shape==0) {
            // Stretched comet body, a narrow trailing plume and a rounded tip.
            profile=mix(.22,1.,smoothstep(0.,.68,v))*mix(1.,.10,smoothstep(.86,1.,v));
            end_mask=smoothstep(0.,.075,v)*(1.-smoothstep(.97,1.,v));
        }else{
            profile=mix(1.15,.62,v)*(1.+.10*sin(v*25.-phase_time*20.));
            end_mask=smoothstep(0.,.04,v)*(1.-smoothstep(.96,1.,v));
        }
        float radius=width*profile*wobble*(sheath?1.52:1.);
        vec3 radial=right*VERTEX.x+across*VERTEX.z;
        VERTEX=p+radial*radius;
        NORMAL=normalize(radial);
    }else if(shape==2) {
        // Alternating peaks in the liquid crown; the tips have narrow fingers.
        float lobes=.53+.47*sin(azimuth*9.+phase_time);
        float tips=.20+.86*pow(lobes,1.6);
        VERTEX.y=-.5+v*tips;
        VERTEX.xz*=1.+v*(.14*sin(azimuth*15.)+.10*cos(azimuth*9.));
        end_mask=(1.-smoothstep(.47,1.,v))*.88+.12;
    }
}

void fragment() {
    float facing=abs(dot(normalize(NORMAL),normalize(VIEW)));
    float rim=pow(1.-facing,2.1);
    float band1=.5+.5*sin(azimuth*2.+along*25.-phase_time*29.);
    float band2=.5+.5*sin(azimuth*5.-along*17.+phase_time*13.);
    float filament=pow(band1,8.)*.68+pow(band2,11.)*.32;
    // Lighting-independent tonal gradient keeps the fluid legible under the
    // night sky, while retaining a dark body and a bright wet highlight.
    vec3 deep=tint.rgb*(shape==1?.51:.68);
    vec3 highlight=mix(tint.rgb,vec3(.91,.99,1.),.78);
    float edge=clamp(rim*.83+filament*.42,0.,1.);
    vec3 col=mix(deep,highlight,edge);
    float alpha=opacity*(.44+.52*facing+.35*rim)*end_mask;
    if(shape==1) {
        col=mix(deep,highlight,clamp(rim*.87+filament*.77,0.,1.));
        if(sheath){alpha*=.26+filament*.60;col=mix(tint.rgb,highlight,edge);}
    }else if(shape==2 || shape==3) {
        col=mix(tint.rgb*.68,highlight,.28+rim*.69);
        alpha*=.53+.47*filament;
    }else if(shape==4) {
        col=mix(deep,highlight,.35+rim*.57+filament*.07);
        alpha=opacity*(.72+.28*rim);
    }else if(sheath){
        alpha*=.42+.4*filament;
    }
    float distance_vis=1.0-smoothstep(23.0,48.0,length(VERTEX));
    ALBEDO=col;
    ALPHA=clamp(alpha*distance_vis*COLOR.a,0.0,1.0);
}

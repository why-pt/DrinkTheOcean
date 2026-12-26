shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform bool camera_bound = false;
uniform bool body_carry = false;
uniform float body_pitch = 0.;
uniform float work_blend = 0.;
uniform vec4 cloth_tint : source_color = vec4(.82,.36,.25,1.);
// UV.x = axial ring parameter, UV.y = old cubic speed at this ring.
// UV2 = old elbow.xy, CUSTOM0 = old second-control.xyz and elbow.z in mesh space.
// The wrist and its tangent stay attached to the item. The other end stays
// OUTSIDE the bottom of the view, at a stable camera-local shoulder, while
// the prop tips. The entire forearm remains visible, not cut or hidden.
void vertex(){
	if(camera_bound){
	float t=UV.x;
	float side=sign(UV2.x);
	vec3 old_d=(MODELVIEW_MATRIX*vec4(UV2.x,UV2.y,CUSTOM0.w,1.)).xyz;
	vec3 old_c=(MODELVIEW_MATRIX*vec4(CUSTOM0.xyz,1.)).xyz;
	vec3 elbow_eye=vec3(side<0. ? -.225 :.375,-.56,-.27);
	vec3 control_eye=elbow_eye+vec3(-side*.045,.098,-.035);
	if(body_carry){
		// Carry the sleeve continuously to the body shoulder. A bare cutoff
		// at the elbow enters the picture naturally when looking down;
		// the shoulder itself remains near the eye, off the lower edge.
		vec3 shoulder=vec3(side*.31,-.245,.23);
		// Forearm bends toward the anatomically plausible elbow, then
		// continues into the upper arm. It reaches slightly farther while
		// working but does not acquire a half-metre virtual shoulder.
		vec3 elbow=vec3(side*.365,-.46,-.105);
		vec3 work_elbow=vec3(side*.325,-.37,-.205);
		float p=-body_pitch;
		mat3 level_to_eye=mat3(vec3(1.,0.,0.),vec3(0.,cos(p),sin(p)),vec3(0.,-sin(p),cos(p)));
		elbow_eye=level_to_eye*shoulder;
		control_eye=level_to_eye*mix(elbow,work_elbow,work_blend);
	}
	mat3 eye_to_model=inverse(mat3(MODELVIEW_MATRIX));
	vec3 dc=eye_to_model*(control_eye-old_c);
	vec3 dd=eye_to_model*(elbow_eye-old_d);
	// Replace only C,D in the original cubic; A,B keep C1 continuity at cuff.
	VERTEX+=3.*t*t*(1.-t)*dc+t*t*t*dd;
	vec3 old_t=normalize(TANGENT);
	vec3 new_t=normalize(old_t*max(.001,UV.y)+(6.*t-9.*t*t)*dc+3.*t*t*dd);
	vec3 k=cross(old_t,new_t);
	float safe_denom=max(.001,1.+dot(old_t,new_t));
	// Rotate each elliptical cross-section as well as its normals; a turned
	// sleeve keeps its thickness and cannot flatten into a triangular ribbon.
	vec3 radial=CUSTOM1.xyz;
	VERTEX+=cross(k,radial)+cross(k,cross(k,radial))/safe_denom;
	NORMAL=normalize(NORMAL+cross(k,NORMAL)+cross(k,cross(k,NORMAL))/safe_denom);
	}
}
void fragment(){
	ALBEDO=cloth_tint.rgb*COLOR.rgb;
	ROUGHNESS=.87;
	SPECULAR=.21;
}

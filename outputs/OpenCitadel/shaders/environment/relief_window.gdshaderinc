// A small window in the intervening cliff and its turf. The heel tracks the
// camera pitch so a steep view never hollows out the supporting surface.
uniform bool reveal_hero = true;

bool relief_window(vec3 relative, float height, float up, vec2 pixel) {
	if (!reveal_hero || height<=.10 || relative.z<=.30) { return false; }
	vec2 d=relative.xy;
	d.y-=clamp(d.y,-.53*up,.58*up);
	float radius2=dot(d,d);
	if (radius2>=1.) { return false; }
	float bayer=mod(floor(pixel.x)+2.*floor(pixel.y),4.)*.25;
	float bottom=-.91*up-.064-.12*bayer;
	return relative.y>bottom && radius2<.29+.69*bayer;
}

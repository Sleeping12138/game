// Shared final surface for the mine, foundry and court. The baked masks
// select the finish; the per-species profile only adjusts nonmetal areas.
float metalness=smoothstep(.17,.87,surface.b);
float grain_weight=(1.-metalness)*(1.-polish);
float soft_skin=finish_bias.x*grain_weight;
float fabric=finish_bias.y*grain_weight*smoothstep(.39,.83,surface.g);
float glaze=max(polish,finish_bias.z*grain_weight*(1.-smoothstep(.61,.91,surface.g)));
float rough=clamp(surface.g,.19,.93);
rough=mix(rough,.36*rough+.39,soft_skin);
rough=mix(rough,.87,fabric);
rough=mix(rough,.17,glaze);
rough=mix(rough,clamp(rough*.80,.21,.52),metalness);
float pale=smoothstep(.57,.95,min(base.r,min(base.g,base.b))+.10)*finish_bias.y*grain_weight;
vec3 wash=base*(.21+.33*metalness+.26*spectral-.06*pale);
wash+=base*vec3(.34,.15,.09)*soft_skin*edge;
wash+=mix(base,vec3(.63,.68,.92),.29)*fabric*edge*.24;
wash+=glaze*vec3(.18,.35,.48)*edge;
float flash=clamp(hurt*.86,0.,1.);
NORMAL=n;
AO=clamp(surface.r,.22,1.);
ROUGHNESS=rough;
METALLIC=metalness*.82;
SPECULAR=clamp(.38+.24*glaze+.12*metalness-.25*fabric-.18*pale,.09,.72);
vec3 dye_lit=base*(1.-.52*flash)*(1.-.20*pale);
vec3 self_lit=mix(wash*mix(.52,1.,AO)+glow,vec3(1.,.955,.84),flash);
ALBEDO=OUTPUT_IS_SRGB ? dye_lit : pow(max(dye_lit,vec3(0.)),vec3(2.2));
EMISSION=OUTPUT_IS_SRGB ? self_lit : pow(max(self_lit,vec3(0.)),vec3(2.2));

#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 frag;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float lens;
    vec2 extent;
    vec2 origin;
    vec2 frame;
};
layout(binding=1) uniform sampler2D mask;
layout(binding=2) uniform sampler2D sharp;
layout(binding=3) uniform sampler2D soft;
float alphaAt(vec2 offset) {
    return texture(mask, qt_TexCoord0 + offset / extent).a;
}
void main() {
    vec2 uv = qt_TexCoord0;
    float a = alphaAt(vec2(0));
    vec2 normal = vec2(0);
    // Gradient of a smoothed silhouette at two bevel widths.
    for (int i=0; i<8; ++i) {
        float angle = float(i)*0.78539816;
        vec2 d = vec2(cos(angle),sin(angle));
        normal += d*(alphaAt(d*extent.y*.022)+alphaAt(d*extent.y*.009))*.2;
    }
    vec2 pos = (origin + uv*extent + normal*extent.y*.15*lens)/frame;
    vec3 bg = mix(texture(sharp,pos).rgb,texture(soft,pos).rgb,.12);
    // Milky glass: lighter towards the top, clearer at the rim where the wallpaper bends through.
    float edge = smoothstep(.12,.75,length(normal));
    vec3 body = mix(bg,vec3(1),mix(.9,.74,uv.y) - edge*.22);
    float rim = dot(normalize(normal+vec2(1e-5)),normalize(vec2(.6,1)))*edge;
    body += vec3(max(rim,0.)*.3 + min(rim,0.)*.06);
    float opacity = a*qt_Opacity*clamp(lens,0.,1.);
    frag = vec4(body*opacity,opacity);
}

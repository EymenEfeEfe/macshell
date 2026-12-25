#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 uv;
layout(std140,binding=0) uniform Block {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    vec4 windowRect;
    vec4 targetRect;
};
void main() {
    uv = qt_MultiTexCoord0;
    float neck = smoothstep(0., .48, progress);
    float slide = smoothstep(.24, 1., progress);
    float row = mix(uv.y, 1., slide);
    float bend = neck * smoothstep(0., 1., row);
    float x = mix(windowRect.x + uv.x * windowRect.z, targetRect.x + uv.x * targetRect.z, bend);
    float mouth = mix(windowRect.y + windowRect.w, targetRect.y + targetRect.w, neck);
    float top = mix(windowRect.y, targetRect.y, slide);
    float y = mix(top, mouth, uv.y);
    gl_Position = qt_Matrix * vec4(x,y,0.,1.);
}

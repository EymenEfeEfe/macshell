#version 440
layout(location=0) in vec2 uv;
layout(location=0) out vec4 color;
layout(std140,binding=0) uniform Block {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    vec4 windowRect;
    vec4 targetRect;
};
layout(binding=1) uniform sampler2D source;
void main() { color = texture(source,uv) * qt_Opacity; }

#define STB_IMAGE_IMPLEMENTATION
#include "ImGui/stb_image.h"


#include "IMAGE/Icon_1.h"
#include "IMAGE/Icon_2.h"
#include "IMAGE/icon_3.h"
#include "IMAGE/icon_4.h"
#include "IMAGE/icon_5.h"
#include "IMAGE/icon_6.h"
#include "IMAGE/icon_7.h"



struct TextureInfo {
    ImTextureID id;
    int x;
    int y;
    int w;
    int h;
};

static TextureInfo textureInfo;

TextureInfo createTexture(const unsigned char *buffer,int len) {
    int w, h, n;
    stbi_uc *data = stbi_load_from_memory(buffer,len, &w, &h, &n, 0);
    GLuint texture;
    glGenTextures(1, &texture);
    glEnable(GL_TEXTURE_2D);
    glBindTexture(GL_TEXTURE_2D, texture);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    if (n == 3) {
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGB, w, h, 0, GL_RGB, GL_UNSIGNED_BYTE, data);
    } else {
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, data);
    }
    stbi_image_free(data);
    textureInfo.id = reinterpret_cast<ImTextureID>((GLuint *) texture);
    textureInfo.w = w;
    textureInfo.h = h;
    return textureInfo;
}



TextureInfo Icon_1;
TextureInfo Icon_2;
TextureInfo icon_3;
TextureInfo icon_4;
TextureInfo icon_5;
TextureInfo icon_6;
TextureInfo icon_7;

void LoadTexture() {


Icon_1 = createTexture(Icon_1_data, sizeof(Icon_1_data));
Icon_2 = createTexture(Icon_2_data, sizeof(Icon_2_data));
icon_3 = createTexture(icon_3_data, sizeof(icon_3_data));
icon_4 = createTexture(icon_4_data, sizeof(icon_4_data));
icon_5 = createTexture(icon_5_data, sizeof(icon_5_data));
icon_6 = createTexture(icon_6_data, sizeof(icon_6_data));
icon_7 = createTexture(icon_7_data, sizeof(icon_7_data));

}

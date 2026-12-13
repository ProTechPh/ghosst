


bool OxSeekbar(const char* label, float* value, float min, float max, float height = 6.0f, float rightMargin = 0.0f) {
    ImGui::PushID(label);
    ImGuiContext& g = *GImGui;
    ImDrawList* draw = ImGui::GetWindowDrawList();

    ImGui::Dummy(ImVec2(0, 4));
    float totalWidth = ImGui::GetContentRegionAvail().x;

    // ---------- 1. CENTERED LABEL (Top Line) ----------
    ImVec2 labelPos = ImGui::GetCursorScreenPos();
    ImVec2 textSize = ImGui::CalcTextSize(label);
    float labelCenterX = labelPos.x + (totalWidth - textSize.x) * 0.5f;
    draw->AddText(ImVec2(labelCenterX, labelPos.y), IM_COL32(235, 240, 245, 255), label);

    // Lipat sa Bagong Linya (New Line)
    ImGui::SetCursorPosY(ImGui::GetCursorPosY() + textSize.y + 6.0f);

    // ---------- 2. CENTERED SEEKBAR RAIL (New Line) ----------
    // Binigyan natin ng allowance sa kanan (Halimbawa: totalWidth - 60.0f) para magkasya ang digital value text sa dulo ng rail
    float railWidth = totalWidth * 0.80f; 
    float seekbarStartX = ImGui::GetCursorScreenPos().x + (totalWidth - (railWidth + 45.0f)) * 0.5f;
    
    ImGui::SetCursorScreenPos(ImVec2(seekbarStartX, ImGui::GetCursorScreenPos().y));
    ImVec2 pos = ImGui::GetCursorScreenPos();
    pos.y += (32.0f - height) * 0.5f; // I-center ang rail vertical sa target area

    // Hitbox
    ImGui::InvisibleButton(label, ImVec2(railWidth, 35.0f));
    if (ImGui::IsItemActive()) {
        float t = (ImGui::GetIO().MousePos.x - pos.x) / railWidth;
        t = fmaxf(0.0f, fminf(1.0f, t));
        *value = min + t * (max - min);
    }

    // Animation & Drawing Rail
    ImGuiStorage* storage = ImGui::GetStateStorage();
    float targetFrac = (*value - min) / (max - min);
    float animFrac = storage->GetFloat(ImGui::GetID("##slide_anim"), targetFrac);
    animFrac = ImLerp(animFrac, targetFrac, g.IO.DeltaTime * 14.0f);
    storage->SetFloat(ImGui::GetID("##slide_anim"), animFrac);

    // Rail backgrounds (Shadow v17 Gold/Obsidian)
    draw->AddRectFilled(pos, ImVec2(pos.x + railWidth, pos.y + height), IM_COL32(28, 23, 17, 255), 4.0f);
    draw->AddRect(pos, ImVec2(pos.x + railWidth, pos.y + height), IM_COL32(74, 58, 30, 180), 4.0f, 0, 1.0f);
    draw->AddRectFilled(pos, ImVec2(pos.x + railWidth * animFrac, pos.y + height), IM_COL32(212, 162, 62, 255), 4.0f);

    // Knob Rendering
    float knobX = pos.x + animFrac * railWidth;
    ImVec2 knobPos = ImVec2(knobX, pos.y + height * 0.5f);

    if (ImGui::IsItemActive()) {
        draw->AddCircleFilled(knobPos, 11.0f, IM_COL32(240, 185, 65, 70));
        draw->AddCircleFilled(knobPos, 7.5f, IM_COL32(255, 238, 195, 255));
    } else if (ImGui::IsItemHovered()) {
        draw->AddCircleFilled(knobPos, 8.5f, IM_COL32(240, 185, 65, 230));
    } else {
        draw->AddCircleFilled(knobPos, 6.5f, IM_COL32(240, 185, 65, 255));
    }

    // Value text sa tabi ng dulo ng bar
    char buf[16]; sprintf(buf, "%.2f", *value);
    ImVec2 valSize = ImGui::CalcTextSize(buf);
    draw->AddText(ImVec2(pos.x + railWidth + 12, pos.y + (height - valSize.y) * 0.5f), IM_COL32(240, 200, 110, 255), buf);

    ImGui::Dummy(ImVec2(0, 4)); 
    ImGui::PopID();
    return ImGui::IsItemActive();
}



bool OxSeekbar(const char* label, int* value, float min, float max, float height = 6.0f, float rightMargin = 0.0f) {
    ImGui::PushID(label);
    ImGuiContext& g = *GImGui;
    ImDrawList* draw = ImGui::GetWindowDrawList();

    ImGui::Dummy(ImVec2(0, 4));
    float totalWidth = ImGui::GetContentRegionAvail().x;

    // ---------- 1. CENTERED LABEL (Top Line) ----------
    ImVec2 labelPos = ImGui::GetCursorScreenPos();
    ImVec2 textSize = ImGui::CalcTextSize(label);
    float labelCenterX = labelPos.x + (totalWidth - textSize.x) * 0.5f;
    draw->AddText(ImVec2(labelCenterX, labelPos.y), IM_COL32(235, 240, 245, 255), label);

    // Lipat sa Bagong Linya (New Line) pagkatapos ng Label
    ImGui::SetCursorPosY(ImGui::GetCursorPosY() + textSize.y + 6.0f);

    // ---------- 2. CENTERED SEEKBAR RAIL (New Line) ----------
    // Kumuha ng 80% width para sa seekbar para maganda ang pagkakasentro at may tabing space para sa value text
    float railWidth = totalWidth * 0.80f; 
    float seekbarStartX = ImGui::GetCursorScreenPos().x + (totalWidth - (railWidth + 45.0f)) * 0.5f;
    
    ImGui::SetCursorScreenPos(ImVec2(seekbarStartX, ImGui::GetCursorScreenPos().y));
    ImVec2 pos = ImGui::GetCursorScreenPos();
    pos.y += (32.0f - height) * 0.5f; // I-center vertical base sa standard item target height

    // Hitbox / Input Logic
    ImGui::InvisibleButton(label, ImVec2(railWidth, 35.0f));
    if (ImGui::IsItemActive()) {
        float t = (ImGui::GetIO().MousePos.x - pos.x) / railWidth;
        t = fmaxf(0.0f, fminf(1.0f, t));
        *value = (int)(min + t * (max - min));
    }

    // ---------- ANIMATION ----------
    ImGuiStorage* storage = ImGui::GetStateStorage();
    float targetFrac = (*value - min) / (max - min);
    float animFrac = storage->GetFloat(ImGui::GetID("##slide_anim"), targetFrac);
    animFrac = ImLerp(animFrac, targetFrac, g.IO.DeltaTime * 14.0f);
    storage->SetFloat(ImGui::GetID("##slide_anim"), animFrac);

    // ---------- RENDERING ----------
    // Base Rail (Background - Shadow v17 Gold/Obsidian)
    draw->AddRectFilled(pos, ImVec2(pos.x + railWidth, pos.y + height), IM_COL32(28, 23, 17, 255), 4.0f);
    draw->AddRect(pos, ImVec2(pos.x + railWidth, pos.y + height), IM_COL32(74, 58, 30, 180), 4.0f, 0, 1.0f);
    
    // Active Fill (Metallic Gold)
    ImU32 colMain = IM_COL32(212, 162, 62, 255);
    draw->AddRectFilled(pos, ImVec2(pos.x + railWidth * animFrac, pos.y + height), colMain, 4.0f);

    // ---------- KNOB ----------
    float knobX = pos.x + animFrac * railWidth;
    ImVec2 knobPos = ImVec2(knobX, pos.y + height * 0.5f);

    if (ImGui::IsItemActive()) {
        draw->AddCircleFilled(knobPos, 11.0f, IM_COL32(240, 185, 65, 70)); // Gold Glow
        draw->AddCircleFilled(knobPos, 7.5f, IM_COL32(255, 238, 195, 255)); 
    } else if (ImGui::IsItemHovered()) {
        draw->AddCircleFilled(knobPos, 8.5f, IM_COL32(240, 185, 65, 230));
    } else {
        draw->AddCircleFilled(knobPos, 6.5f, IM_COL32(240, 185, 65, 255));
    }

    // ---------- VALUE TEXT ----------
    char buf[16]; sprintf(buf, "%d", *value);
    ImVec2 valSize = ImGui::CalcTextSize(buf);
    draw->AddText(ImVec2(pos.x + railWidth + 12, pos.y + (height - valSize.y) * 0.5f), IM_COL32(240, 200, 110, 255), buf);

    ImGui::Dummy(ImVec2(0, 4)); 
    ImGui::PopID();
    return ImGui::IsItemActive();
}








bool OxSwitch(const char* label, bool* value,
              const char* icon = nullptr, ImU32 iconColor = IM_COL32(0, 210, 255, 255),
              float width = 76.0f, float height = 26.0f, float rightMargin = 12.0f)
{
    ImGui::PushID(label);
    ImDrawList* draw = ImGui::GetWindowDrawList();
    ImGuiContext& g = *GImGui;

    ImGui::Dummy(ImVec2(0, 4));
    
    // ---------- LABEL & OPTIONAL ICON ----------
    ImVec2 labelPos = ImGui::GetCursorScreenPos();
    labelPos.y += (height - g.FontSize) * 0.5f;
    float currentX = labelPos.x + 4.0f;

    if (icon) {
        draw->AddText(ImVec2(currentX, labelPos.y), iconColor, icon);
        currentX += ImGui::CalcTextSize(icon).x + 6.0f;
    }
    draw->AddText(ImVec2(currentX, labelPos.y), IM_COL32(230, 235, 240, 255), label);

    // ---------- TOGGLE POSITION DETECTION ----------
    float toggleX;
    if (ImGui::GetColumnsCount() > 1) {
        toggleX = ImGui::GetCursorScreenPos().x + ImGui::GetColumnWidth() - width - rightMargin;
    } else {
        toggleX = ImGui::GetWindowPos().x + ImGui::GetWindowWidth() - width - rightMargin;
    }

    ImVec2 pos(toggleX, ImGui::GetCursorScreenPos().y);
    ImGui::SetCursorScreenPos(pos);

    ImGui::InvisibleButton("##toggle_btn", ImVec2(width, height));
    bool hovered = ImGui::IsItemHovered();
    if (ImGui::IsItemClicked()) *value = !*value;

    // Smooth Lerp Animation
    ImGuiStorage* storage = ImGui::GetStateStorage();
    ImGuiID animID = ImGui::GetID("##switch_anim");
    float anim = storage->GetFloat(animID, *value ? 1.0f : 0.0f);
    anim = ImLerp(anim, *value ? 1.0f : 0.0f, g.IO.DeltaTime * 14.0f);
    storage->SetFloat(animID, anim);

    // Modern Color Palette Blending
    ImU32 bg_color = ImGui::GetColorU32(ImLerp(ImVec4(0.08f, 0.09f, 0.12f, 1.0f), ImVec4(0.00f, 0.50f, 0.65f, 0.40f), anim));
    ImU32 knob_color = ImGui::GetColorU32(ImLerp(ImVec4(0.40f, 0.44f, 0.50f, 1.0f), ImVec4(0.00f, 0.83f, 1.00f, 1.00f), anim));
    ImU32 border_color = hovered ? IM_COL32(255, 255, 255, 35) : IM_COL32(255, 255, 255, 12);

    // Draw Pillar Track
    draw->AddRectFilled(pos, ImVec2(pos.x + width, pos.y + height), bg_color, height * 0.5f);
    draw->AddRect(pos, ImVec2(pos.x + width, pos.y + height), border_color, height * 0.5f, 0, 1.0f);

    // Draw Smooth Slider Knob Pill
    float knobRadius = (height - 6.0f) * 0.5f;
    float startX = pos.x + 3.0f + knobRadius;
    float endX = pos.x + width - 3.0f - knobRadius;
    float currentKnobX = startX + anim * (endX - startX);

    draw->AddCircleFilled(ImVec2(currentKnobX, pos.y + height * 0.5f), knobRadius, knob_color, 16);

    ImGui::SetCursorScreenPos(ImVec2(pos.x, pos.y + height));
    ImGui::Dummy(ImVec2(0, 4));
    ImGui::PopID();
    return hovered;
}




// Nagdagdag ng favValue parameter (default is nullptr)
bool OxChip(const char* label, bool* value, bool* favValue = nullptr, float height = 34.0f)
{
    ImGuiWindow* window = ImGui::GetCurrentWindow();
    if (window->SkipItems) return false;

    ImGuiContext& g = *GImGui;
    ImDrawList* draw = window->DrawList;
    float chipWidth = ImGui::GetContentRegionAvail().x;
    ImVec2 pos = ImGui::GetCursorScreenPos();
    ImRect bb(pos, ImVec2(pos.x + chipWidth, pos.y + height));

    ImGui::PushID(label);

    ImGui::SetCursorScreenPos(pos);
    bool pressed = ImGui::Selectable("##full_chip", false, ImGuiSelectableFlags_None, ImVec2(chipWidth, height));
    bool hovered = ImGui::IsItemHovered();
    bool active = ImGui::IsItemActive();

    if (pressed) {
        float touchX = g.IO.MousePos.x - pos.x;
        float favAreaWidth = (favValue != nullptr) ? 46.0f : 0.0f;

        if (favValue != nullptr && touchX < favAreaWidth) {
            *favValue = !*favValue; 
        } else {
            *value = !*value; 
        }
    }

    if (hovered && g.IO.MouseDownDuration[0] >= 0.5f) {
        ImGui::OpenPopup(label);
    }

    // Animation Lerp
    ImGuiStorage* storage = ImGui::GetStateStorage();
    float anim = storage->GetFloat(ImGui::GetID("##chip_anim"), *value ? 1.0f : 0.0f);
    anim = ImLerp(anim, (*value ? 1.0f : 0.0f), g.IO.DeltaTime * 14.0f);
    storage->SetFloat(ImGui::GetID("##chip_anim"), anim);

    // Shadow v17 Obsidian + Metallic Gold Row
    ImU32 colBg = ImGui::GetColorU32(ImLerp(ImVec4(0.085f, 0.072f, 0.055f, 0.92f), ImVec4(0.18f, 0.135f, 0.055f, 0.72f), anim));
    if (active) colBg = IM_COL32(42, 33, 18, 230);

    draw->AddRectFilled(bb.Min, bb.Max, colBg, 5.0f);
    draw->AddRect(bb.Min, bb.Max, ImGui::GetColorU32(ImLerp(ImVec4(0.32f, 0.25f, 0.13f, 0.55f), ImVec4(0.94f, 0.73f, 0.25f, 0.85f), anim)), 5.0f, 0, 1.0f);

    // Favorite/Star Action Area
    float favWidth = (favValue != nullptr) ? 42.0f : 0.0f;
    if (favValue != nullptr) {
        ImU32 starCol = (*favValue) ? IM_COL32(240, 185, 65, 255) : IM_COL32(120, 105, 80, 150);
        ImVec2 starSize = ImGui::CalcTextSize(ICON_STAR);
        ImVec2 starPos = ImVec2(bb.Min.x + (favWidth - starSize.x) * 0.5f, bb.Min.y + (height - starSize.y) * 0.5f);
        draw->AddText(starPos, starCol, ICON_STAR);
        draw->AddLine(ImVec2(bb.Min.x + favWidth, bb.Min.y + 8), ImVec2(bb.Min.x + favWidth, bb.Max.y - 8), IM_COL32(212, 162, 62, 40));
    }

    // Left subtle gold accent bar when ON
    if (anim > 0.02f) {
        draw->AddRectFilled(ImVec2(bb.Min.x, bb.Min.y + 6), ImVec2(bb.Min.x + 3.0f, bb.Max.y - 6), IM_COL32(240, 185, 65, (int)(255 * anim)), 2.0f);
    }

    // Text Alignment Block
    ImVec2 textSize = ImGui::CalcTextSize(label);
    float textX = bb.Min.x + favWidth + 12.0f;
    ImU32 colText = ImGui::GetColorU32(ImLerp(ImVec4(0.92f, 0.90f, 0.86f, 0.95f), ImVec4(0.98f, 0.85f, 0.48f, 1.00f), anim));
    draw->AddText(ImVec2(textX, bb.Min.y + (height - textSize.y) * 0.5f), colText, label);

    // Right-aligned Pill Toggle Switch (Shadow v17 style)
    float pillW = 36.0f;
    float pillH = 18.0f;
    ImVec2 pillMin(bb.Max.x - pillW - 10.0f, bb.Min.y + (height - pillH) * 0.5f);
    ImVec2 pillMax(pillMin.x + pillW, pillMin.y + pillH);
    ImU32 pillBg = ImGui::GetColorU32(ImLerp(ImVec4(0.14f, 0.12f, 0.09f, 1.0f), ImVec4(0.83f, 0.64f, 0.24f, 1.0f), anim));
    ImU32 pillBorder = ImGui::GetColorU32(ImLerp(ImVec4(0.38f, 0.30f, 0.16f, 0.85f), ImVec4(0.98f, 0.82f, 0.40f, 1.0f), anim));
    draw->AddRectFilled(pillMin, pillMax, pillBg, pillH * 0.5f);
    draw->AddRect(pillMin, pillMax, pillBorder, pillH * 0.5f, 0, 1.0f);
    float knobR = (pillH - 6.0f) * 0.5f;
    float knobX = (pillMin.x + 3.0f + knobR) + anim * ((pillMax.x - 3.0f - knobR) - (pillMin.x + 3.0f + knobR));
    ImU32 knobCol = ImGui::GetColorU32(ImLerp(ImVec4(0.85f, 0.82f, 0.76f, 1.0f), ImVec4(1.0f, 0.98f, 0.92f, 1.0f), anim));
    draw->AddCircleFilled(ImVec2(knobX, pillMin.y + pillH * 0.5f), knobR, knobCol, 16);

    ImGui::PopID();
    ImGui::SetCursorScreenPos(ImVec2(pos.x, pos.y + height + g.Style.ItemSpacing.y));
    return pressed;
}








bool OxSelector(const char* label, int* current, const std::vector<std::string>& items,
                float height = 32.0f, float rightMargin = 0.0f) 
{
    ImGuiWindow* window = ImGui::GetCurrentWindow();
    if (window->SkipItems) return false;

    ImGui::PushID(label);
    ImGuiContext& g = *GImGui;
    ImDrawList* draw = ImGui::GetWindowDrawList();

    ImGui::Dummy(ImVec2(0, 5));
    float totalWidth = ImGui::GetContentRegionAvail().x;

    // ---------- 1. CENTERED LABEL (Top Line) ----------
    ImVec2 labelPos = ImGui::GetCursorScreenPos();
    ImVec2 textSize = ImGui::CalcTextSize(label);
    float labelCenterX = labelPos.x + (totalWidth - textSize.x) * 0.5f;
    
    // Render Label
    draw->AddText(ImVec2(labelCenterX + 1, labelPos.y + 1), IM_COL32(0, 0, 0, 150), label);
    draw->AddText(ImVec2(labelCenterX, labelPos.y), IM_COL32(230, 230, 230, 255), label);

    // Lipat sa Bagong Linya (New Line) pagkatapos ng Label
    ImGui::SetCursorPosY(ImGui::GetCursorPosY() + textSize.y + 6.0f);

    // ---------- 2. CENTERED SELECTOR BOX (New Line) ----------
    // Pwede mong i-adjust ang lapad ng box dito (halimbawa, 85% ng kabuuang lapad para maganda tignan)
    float boxWidth = totalWidth * 0.85f; 
    float boxStartX = ImGui::GetCursorScreenPos().x + (totalWidth - boxWidth) * 0.5f;
    
    ImGui::SetCursorScreenPos(ImVec2(boxStartX, ImGui::GetCursorScreenPos().y));
    ImVec2 pos = ImGui::GetCursorScreenPos();
    
    // Hitbox
    ImGui::InvisibleButton("##selector_btn", ImVec2(boxWidth, height));
    bool hovered = ImGui::IsItemHovered();
    bool active = ImGui::IsItemActive();

    // ---------- ANIMATION & COLORS ----------
    ImGuiStorage* storage = ImGui::GetStateStorage();
    float anim = storage->GetFloat(ImGui::GetID("##sel_anim"), 0.0f);
    anim = ImLerp(anim, active ? 1.0f : 0.0f, g.IO.DeltaTime * 12.0f);
    storage->SetFloat(ImGui::GetID("##sel_anim"), anim);

    ImU32 colBg = ImGui::GetColorU32(ImLerp(ImVec4(0.085f, 0.072f, 0.055f, 1.0f), ImVec4(0.20f, 0.15f, 0.06f, 1.0f), anim));
    ImU32 colBorder = hovered ? IM_COL32(240, 185, 65, 220) : IM_COL32(95, 74, 36, 170);
    
    // Render Box
    draw->AddRectFilled(pos, ImVec2(pos.x + boxWidth, pos.y + height), colBg, 5.0f);
    draw->AddRect(pos, ImVec2(pos.x + boxWidth, pos.y + height), colBorder, 5.0f, 0, 1.0f);

    // Click Logic
    ImVec2 center = ImVec2(pos.x + boxWidth / 2.0f, pos.y + height / 2.0f);
    if (ImGui::IsItemClicked()) {
        if (ImGui::GetIO().MousePos.x < center.x) {
            *current = (*current - 1 + items.size()) % items.size();
        } else {
            *current = (*current + 1) % items.size();
        }
    }

    // Arrows
    ImU32 arrowCol = IM_COL32(0, 255, 255, 220);
    draw->AddTriangleFilled(ImVec2(pos.x + 8, center.y), ImVec2(pos.x + 16, center.y - 5), ImVec2(pos.x + 16, center.y + 5), arrowCol);
    draw->AddTriangleFilled(ImVec2(pos.x + boxWidth - 8, center.y), ImVec2(pos.x + boxWidth - 16, center.y - 5), ImVec2(pos.x + boxWidth - 16, center.y + 5), arrowCol);

    // Center Text inside Box
    std::string currentText = items[*current];
    ImVec2 tSize = ImGui::CalcTextSize(currentText.c_str());
    
    window->DrawList->PushClipRect(pos, ImVec2(pos.x + boxWidth, pos.y + height), true);
    draw->AddText(ImVec2(center.x - tSize.x / 2.0f, center.y - tSize.y / 2.0f), IM_COL32(255, 255, 255, 255), currentText.c_str());
    window->DrawList->PopClipRect();

    ImGui::Dummy(ImVec2(0, 5));
    ImGui::PopID();
    return active;
}





bool OxButton(const char* label, ImVec2 size = ImVec2(120, 32),
              const char* icon = nullptr, ImU32 iconColor = IM_COL32(0, 210, 255, 255))
{
    ImGui::PushID(label);
    ImDrawList* draw = ImGui::GetWindowDrawList();
    ImGuiContext& g = *GImGui;
    ImVec2 pos = ImGui::GetCursorScreenPos();
    ImVec2 end = ImVec2(pos.x + size.x, pos.y + size.y);

    ImGui::InvisibleButton(label, size);
    bool hovered = ImGui::IsItemHovered();
    bool clicked = ImGui::IsItemClicked();

    ImGuiStorage* storage = ImGui::GetStateStorage();
    float anim = storage->GetFloat(ImGui::GetID("##btn_anim"), 0.0f);
    anim = ImLerp(anim, hovered ? 1.0f : 0.0f, g.IO.DeltaTime * 12.0f);
    storage->SetFloat(ImGui::GetID("##btn_anim"), anim);

    // Modern Minimalist Dynamic State Configurations
    ImU32 bgColor = ImGui::GetColorU32(ImLerp(ImVec4(0.12f, 0.14f, 0.18f, 1.0f), ImVec4(0.00f, 0.40f, 0.50f, 0.50f), anim));
    if (ImGui::IsItemActive()) bgColor = IM_COL32(0, 160, 200, 180);

    draw->AddRectFilled(pos, end, bgColor, 6.0f);
    draw->AddRect(pos, end, ImGui::GetColorU32(ImLerp(ImVec4(1,1,1,0.05f), ImVec4(0.00f, 0.83f, 1.00f, 0.50f), anim)), 6.0f, 0, 1.0f);

    // Alignment Systems
    ImVec2 textSize = ImGui::CalcTextSize(label);
    ImVec2 textPos = ImVec2(pos.x + (size.x - textSize.x) * 0.5f, pos.y + (size.y - textSize.y) * 0.5f);

    if (icon) {
        ImVec2 iconSize = ImGui::CalcTextSize(icon);
        float spacing = 6.0f;
        float totalWidth = iconSize.x + spacing + textSize.x;
        
        float startX = pos.x + (size.x - totalWidth) * 0.5f;
        draw->AddText(ImVec2(startX, pos.y + (size.y - iconSize.y) * 0.5f), iconColor, icon);
        textPos.x = startX + iconSize.x + spacing;
    }

    draw->AddText(textPos, IM_COL32(240, 242, 245, 255), label);

    ImGui::PopID();
    return clicked;
}


bool OxCombo(const char* label, int* current_item, const std::vector<std::string>& items, 
             float height = 34.0f, float rightMargin = 0.0f) 
{
    ImGuiWindow* window = ImGui::GetCurrentWindow();
    if (window->SkipItems) return false;

    ImGui::PushID(label);
    ImGuiContext& g = *GImGui;
    ImDrawList* draw = ImGui::GetWindowDrawList();

    ImGui::Dummy(ImVec2(0, 4));
    float totalWidth = ImGui::GetContentRegionAvail().x;

    // ---------- 1. CENTERED LABEL (Top Line) ----------
    ImVec2 labelPos = ImGui::GetCursorScreenPos();
    ImVec2 textSize = ImGui::CalcTextSize(label);
    float labelCenterX = labelPos.x + (totalWidth - textSize.x) * 0.5f;
    draw->AddText(ImVec2(labelCenterX, labelPos.y), IM_COL32(230, 235, 240, 255), label);

    // Lipat sa Bagong Linya (New Line)
    ImGui::SetCursorPosY(ImGui::GetCursorPosY() + textSize.y + 6.0f);

    // ---------- 2. CENTERED COMBO FRAME (New Line) ----------
    float boxWidth = totalWidth * 0.85f;
    float boxStartX = ImGui::GetCursorScreenPos().x + (totalWidth - boxWidth) * 0.5f;
    
    ImGui::SetCursorScreenPos(ImVec2(boxStartX, ImGui::GetCursorScreenPos().y));
    ImVec2 pos = ImGui::GetCursorScreenPos();
    
    const char* preview_text = (current_item && *current_item >= 0 && *current_item < (int)items.size()) 
                               ? items[*current_item].c_str() : "";

    ImU32 autoBgColor        = IM_COL32(8, 9, 12, 255);
    ImU32 autoBgHoveredColor = IM_COL32(16, 18, 24, 255);
    ImU32 autoBgActiveColor  = IM_COL32(12, 14, 18, 255);
    ImU32 autoBorderColor    = IM_COL32(255, 255, 255, 12);

    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 6.0f);     
    ImGui::PushStyleVar(ImGuiStyleVar_FrameBorderSize, 1.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(12.0f, (height - g.FontSize) * 0.5f));
    ImGui::PushStyleVar(ImGuiStyleVar_SelectableTextAlign, ImVec2(0.5f, 0.5f)); // Gitna ang preview text

    ImGui::PushStyleColor(ImGuiCol_FrameBg, autoBgColor);
    ImGui::PushStyleColor(ImGuiCol_FrameBgHovered, autoBgHoveredColor);
    ImGui::PushStyleColor(ImGuiCol_FrameBgActive, autoBgActiveColor);
    ImGui::PushStyleColor(ImGuiCol_Border, autoBorderColor);

    ImGui::SetNextItemWidth(boxWidth);
    bool is_open = ImGui::BeginCombo("##combo_box", preview_text, ImGuiComboFlags_NoArrowButton);
    
    ImGui::PopStyleColor(4);
    ImGui::PopStyleVar(4);

    // Animations & Accent Borders
    bool hovered = ImGui::IsItemHovered();
    bool active = ImGui::IsItemActive() || is_open;
    ImGuiStorage* storage = ImGui::GetStateStorage();
    float anim = storage->GetFloat(ImGui::GetID("##combo_anim"), 0.0f);
    anim = ImLerp(anim, active ? 1.0f : (hovered ? 0.4f : 0.0f), g.IO.DeltaTime * 14.0f);
    storage->SetFloat(ImGui::GetID("##combo_anim"), anim);

    if (anim > 0.01f) {
        draw->AddRect(pos, ImVec2(pos.x + boxWidth, pos.y + height), IM_COL32(0, 210, 255, (int)(120 * anim)), 6.0f, 0, 1.0f);
    }

    // Chevron Decoration
    ImVec2 arrowCenter = ImVec2(pos.x + boxWidth - 16.0f, pos.y + height / 2.0f);
    ImU32 arrowCol = ImGui::GetColorU32(ImLerp(ImVec4(0.55f, 0.58f, 0.65f, 0.8f), ImVec4(0.00f, 0.83f, 1.00f, 1.00f), anim));
    if (is_open) {
        draw->AddTriangleFilled(ImVec2(arrowCenter.x - 4, arrowCenter.y + 2), ImVec2(arrowCenter.x, arrowCenter.y - 2), ImVec2(arrowCenter.x + 4, arrowCenter.y + 2), arrowCol);
    } else {
        draw->AddTriangleFilled(ImVec2(arrowCenter.x - 4, arrowCenter.y - 2), ImVec2(arrowCenter.x, arrowCenter.y + 2), ImVec2(arrowCenter.x + 4, arrowCenter.y - 2), arrowCol);
    }

    // Popup List Items
    bool value_changed = false;
    if (is_open) {
        ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 6.0f);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(4.0f, 4.0f)); 
        ImGui::PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(0, 3));
        ImGui::PushStyleVar(ImGuiStyleVar_SelectableTextAlign, ImVec2(0.5f, 0.5f)); // Gitna ang items sa popup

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
        ImGui::PopStyleVar(4);
        ImGui::EndCombo();
    }

    ImGui::Dummy(ImVec2(0, 4));
    ImGui::PopID();
    return value_changed;
}





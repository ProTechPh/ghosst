

intptr_t Class_Input_GetTouch;
uintptr_t Class_Input_get_touchSupported;
uintptr_t Class_Input_get_touchCount;
uintptr_t Class_Input_get_mousePosition;
uintptr_t Screen_get_width;
uintptr_t Screen_get_height;
uintptr_t Screen_get_dpi;
uintptr_t TutorialManage_IsTutorial;
uintptr_t SystemSettings_vulkan[3];
uintptr_t Class_Input_INTERNAL_CALL_GetTouch = 0;



enum TouchPhase : int {
    Began = 0,
    Moved = 1,
    Stationary = 2,
    Ended = 3,
    Canceled = 4,
};

struct UnityEngine_Touch_Fields {
    int32_t m_FingerId;
    Vector2 m_Position;
    Vector2 m_RawPosition;
    Vector2 m_PositionDelta;
    float m_TimeDelta;
    int32_t m_TapCount;
    int32_t m_Phase;
    int32_t m_Type;
    float m_Pressure;
    float m_maximumPossiblePressure;
    float m_Radius;
    float m_RadiusVariance;
    float m_AltitudeAngle;
    float m_AzimuthAngle;
};


typedef UnityEngine_Touch_Fields (*_Input_GetTouch)(void* instance, int index);
_Input_GetTouch Input_GetTouch = nullptr;


bool UpdateAllOffset() {
    std::string filesDir = GetFilesDirPath();

    if (filesDir.find("com.garena.game.codm") != std::string::npos) {
        Class_Input_GetTouch = m_unity + 0x5307FEC;
        Class_Input_get_mousePosition = m_unity + 0x5307994; // getOffset("Input", "Methods", "get_mousePosition"); //public static Vector3 get_mousePosition() { }
        Class_Input_get_touchCount = m_unity + 0x5307FDC; // getOffset("Input", "Methods", "get_touchCount"); //public static int get_touchCount() { }
        Class_Input_get_touchSupported = m_unity + 0x53080D4; // getOffset("Input", "Methods", "get_touchSupported"); //public static bool get_touchSupported() { }
        
        Screen_get_dpi = m_unity + 0x5339A00; // getOffset("Screen", "Methods", "get_dpi"); //public static float get_dpi() { }
        Screen_get_height = m_unity + 0x53000C0; // getOffset("Screen", "Methods", "get_height"); //public static int get_height() { }
        Screen_get_width = m_unity + 0x530005C; // getOffset("Screen", "Methods", "get_width"); //public static int get_width() { }
        
        SystemSettings_vulkan[0] = m_unity + 0xAFBA068;
        SystemSettings_vulkan[1] = m_unity + 0xAFB9F44;
        SystemSettings_vulkan[2] = m_unity + 0xAFBA18C;
        TutorialManage_IsTutorial = m_unity + 0xCCC3240;
        
        uintptr_t touch_address = getAbsoluteAddress("libunity.so", 0x5307FEC); 
        Input_GetTouch = (_Input_GetTouch)touch_address;
    

        return true;
    }





    return false;
}








bool xget_touchSupported(void *instance) {
    return reinterpret_cast<bool(__fastcall *)(void *)>(Class_Input_get_touchSupported)(instance);
}

int xget_touchCount() {
    return reinterpret_cast<int(__fastcall *)()>(Class_Input_get_touchCount)();
}

Vector3 xget_mousePosition(void *instance) {
    return reinterpret_cast<Vector3(__fastcall *)(void *)>(Class_Input_get_mousePosition)(instance);
}

int xget_width() {
    return reinterpret_cast<int(__fastcall *)()>(Screen_get_width)();
}

int xget_height() {
    return reinterpret_cast<int(__fastcall *)()>(Screen_get_height)();
}

int xget_dpi() {
    return reinterpret_cast<int(__fastcall *)()>(Screen_get_dpi)();
}




void ImGui_GetTouch(ImGuiIO* io, int screenHeight) {
    if (!io) return;

    // Gamitin ang nullptr para sa static methods ng Unity
    if (xget_touchCount() > 0) {
        if (xget_touchSupported(nullptr)) {
            
            // Kunin ang unang touch (Index 0)
            UnityEngine_Touch_Fields touch = Input_GetTouch(nullptr, 0);

            // Kunin ang posisyon sa screen at i-flip ang Y-axis para sa ImGui
            Vector3 mousePos = xget_mousePosition(nullptr);
            io->MousePos = ImVec2(mousePos.x, (float)screenHeight - mousePos.y);

            switch (touch.m_Phase) {
                case TouchPhase::Began:
                case TouchPhase::Stationary:
                case TouchPhase::Moved:
                    io->MouseDown[0] = true;
                    break;

                case TouchPhase::Ended:
                case TouchPhase::Canceled:
                    io->MouseDown[0] = false;
                    break;

                default:
                    break;
            }
        }
    } else {
        // I-release ang touch/click kapag walang daliri sa screen
        io->MouseDown[0] = false;
    }
}







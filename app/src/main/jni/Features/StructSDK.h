#pragma once

#include <cstdint>

uintptr_t Class_Camera_getAllCamera;

class Transform;
class Weapon;

// ==========================================
// COMPONENT & TRANSFORM
// ==========================================

class Component {
public:
    Transform *get_transform() {
        if (!Class_Component_get_transform) return nullptr;
        auto _Component_get_transform = reinterpret_cast<Transform *(*)(Component *)>(Class_Component_get_transform);
        return _Component_get_transform(this); 
    }
    String *get_name() {
        if (Class_Object_get_name <= m_unity) return nullptr;
        using fn_t = String *(*)(Component *);
        auto _Object_get_name = reinterpret_cast<fn_t>(Class_Object_get_name);
        return Tools::IsPtrValid((void*)_Object_get_name) ? _Object_get_name(this) : nullptr;
    }
};

class Transform : public Component {
public:
    Vector3 get_position() {
        if (!Class_Transform_get_position) return {0.0f, 0.0f, 0.0f};
        
        // Handling ARM64 / IL2CPP Vector3 Return ABI
        using fn_t = Vector3 (*)(Transform *);
        auto _Transform_get_position = reinterpret_cast<fn_t>(Class_Transform_get_position);
        
        return Tools::IsPtrValid((void*)_Transform_get_position) ? _Transform_get_position(this) : Vector3{0.0f, 0.0f, 0.0f};
    }
    int get_childCount() {
        if (Class_Transform_get_childCount <= m_unity) return 0;
        using fn_t = int (*)(Transform *);
        auto _Transform_get_childCount = reinterpret_cast<fn_t>(Class_Transform_get_childCount);
        return Tools::IsPtrValid((void*)_Transform_get_childCount) ? _Transform_get_childCount(this) : 0;
    }
    Transform *GetChild(int index) {
        if (Class_Transform_GetChild <= m_unity) return nullptr;
        using fn_t = Transform *(*)(Transform *, int);
        auto _Transform_GetChild = reinterpret_cast<fn_t>(Class_Transform_GetChild);
        return Tools::IsPtrValid((void*)_Transform_GetChild) ? _Transform_GetChild(this, index) : nullptr;
    }
};

// ==========================================
// CAMERA & WORLD TO SCREEN
// ==========================================

class Camera : public Component {
public:
    static Camera *get_main() {
        if (!Class_Camera_get_main) return nullptr;
        using fn_t = Camera *(*)();
        auto _Camera_get_main = reinterpret_cast<fn_t>(Class_Camera_get_main);
        
        return Tools::IsPtrValid((void *)_Camera_get_main) ? _Camera_get_main() : nullptr;
    }
};

inline Vector3 WorldToScreenPoint(Vector3 position) {
    auto mainCam = Camera::get_main();
    if (!Tools::IsPtrValid(mainCam) || !Class_Camera_WorldToScreenPoint) return {0.0f, 0.0f, 0.0f};

    using fn_t = Vector3 (*)(Camera *, Vector3);
    auto _Camera_WorldToScreenPoint = reinterpret_cast<fn_t>(Class_Camera_WorldToScreenPoint);
    
    return Tools::IsPtrValid((void*)_Camera_WorldToScreenPoint) ? _Camera_WorldToScreenPoint(mainCam, position) : Vector3{0.0f, 0.0f, 0.0f};
}

// ==========================================
// WEAPON WRAPPER
// ==========================================

class Weapon {
public:
    void set_AutoAssistAimRatesAiming(float value) {
        static uintptr_t off = getOffset("Weapon", "Fields", "m_AutoAssistAimRatesAiming");
        uintptr_t ptr = (uintptr_t)this + off;
        if (Tools::IsPtrValid((void*)ptr)) *(float*)ptr = value;
    }

    void set_AutoLockTime(float value) {
        static uintptr_t off = getOffset("Weapon", "Fields", "m_AutoLockTime");
        uintptr_t ptr = (uintptr_t)this + off;
        if (Tools::IsPtrValid((void*)ptr)) *(float*)ptr = value;
    }
};

// ==========================================
// ATTACKABLE TARGET & PAWN
// ==========================================

class AttackableTargetInfo {
public:
    float m_Health() {
        if (!Class_AttackableTarget_m_Health) return 0.0f;
        uintptr_t ptr = (uintptr_t)this + Class_AttackableTarget_m_Health;
        return Tools::IsPtrValid((void*)ptr) ? *(float *)ptr : 0.0f;
    } 
    
    float m_MaxHealth() {
        if (!Class_AttackableTarget_m_MaxHealth) return 0.0f;
        uintptr_t ptr = (uintptr_t)this + Class_AttackableTarget_m_MaxHealth;
        return Tools::IsPtrValid((void*)ptr) ? *(float *)ptr : 0.0f;
    }   
    
    float m_ExtraHealth() {
        if (!Class_AttackableTarget_m_ExtraHealth) return 0.0f;
        uintptr_t ptr = (uintptr_t)this + Class_AttackableTarget_m_ExtraHealth;
        return Tools::IsPtrValid((void*)ptr) ? *(float *)ptr : 0.0f;
    }   
    
    float m_MaxExtraHealth() {
        if (!Class_AttackableTarget_m_MaxExtraHealth) return 0.0f;
        uintptr_t ptr = (uintptr_t)this + Class_AttackableTarget_m_MaxExtraHealth;
        return Tools::IsPtrValid((void*)ptr) ? *(float *)ptr : 0.0f;
    }   
};

class AttackableTarget {
public:    
    AttackableTargetInfo *m_AttackableInfo() {
        if (!Class_AttackableTarget_m_AttackableInfo) return nullptr;
        uintptr_t ptr = (uintptr_t)this + Class_AttackableTarget_m_AttackableInfo;
        return Tools::IsPtrValid((void*)ptr) ? *(AttackableTargetInfo **)ptr : nullptr;
    } 
};

class Pawn : public AttackableTarget {
public:  
    Vector3 get_LastPawnPos() {
        if (!Class_Pawn_get_LastPawnPos) return {0.0f, 0.0f, 0.0f};
        using fn_t = Vector3 (*)(Pawn *);
        auto _Pawn_get_LastPawnPos = reinterpret_cast<fn_t>(Class_Pawn_get_LastPawnPos);
        return Tools::IsPtrValid((void*)_Pawn_get_LastPawnPos) ? _Pawn_get_LastPawnPos(this) : Vector3{0.0f, 0.0f, 0.0f};
    }
    
    Vector3 get_HeadPosition() {
        if (!Class_Pawn_get_HeadPosition) return {0.0f, 0.0f, 0.0f};
        using fn_t = Vector3 (*)(Pawn *);
        auto _Pawn_get_HeadPosition = reinterpret_cast<fn_t>(Class_Pawn_get_HeadPosition);
        return Tools::IsPtrValid((void*)_Pawn_get_HeadPosition) ? _Pawn_get_HeadPosition(this) : Vector3{0.0f, 0.0f, 0.0f};
    }

    bool m_IsBot() {
        if (!Class_Pawn_m_IsBot) return false;
        uintptr_t ptr = (uintptr_t)this + Class_Pawn_m_IsBot;
        return Tools::IsPtrValid((void*)ptr) ? *(bool *)ptr : false;
    }
    
    bool m_IsAlive() {
        if (!Class_Pawn_m_IsAlive) return false;
        uintptr_t ptr = (uintptr_t)this + Class_Pawn_m_IsAlive;
        return Tools::IsPtrValid((void*)ptr) ? *(bool *)ptr : false;
    }
    
    bool m_IsFadeOut() {
        if (!Class_Pawn_IsFadeOut) return false;
        uintptr_t ptr = (uintptr_t)this + Class_Pawn_IsFadeOut;
        return Tools::IsPtrValid((void*)ptr) ? *(bool *)ptr : false;
    }

    bool isInSlideTackle() {
        uintptr_t ptr = (uintptr_t)this + gOff["km_InSlideTackle"];
        return Tools::IsPtrValid((void*)ptr) ? *(bool *)ptr : false;
    }

    bool isJumpingUp() {
        uintptr_t ptr = (uintptr_t)this + gOff["km_IsJumpingUp"];
        return Tools::IsPtrValid((void*)ptr) ? *(bool *)ptr : false;
    }
    
    String *get_PlayerName() {
        if (!Class_Pawn_get_PlayerName) return nullptr;
        using fn_t = String *(*)(Pawn *);
        auto _Pawn_get_PlayerName = reinterpret_cast<fn_t>(Class_Pawn_get_PlayerName);
        return Tools::IsPtrValid((void*)_Pawn_get_PlayerName) ? _Pawn_get_PlayerName(this) : nullptr;
    }
    
    unsigned int get_TeamSeatId() {
        if (!Class_Pawn_get_TeamSeatId) return 0;
        using fn_t = unsigned int (*)(Pawn *);
        auto _Pawn_get_TeamSeatId = reinterpret_cast<fn_t>(Class_Pawn_get_TeamSeatId);
        return Tools::IsPtrValid((void*)_Pawn_get_TeamSeatId) ? _Pawn_get_TeamSeatId(this) : 0;
    }

    Weapon *getCurrentWeapon() {
        if (!get_CurrentWeapon) return nullptr;
        using fn_t = Weapon *(*)(Pawn *);
        auto fn = reinterpret_cast<fn_t>(get_CurrentWeapon);
        return Tools::IsPtrValid((void *)fn) ? fn(this) : nullptr;
    }

    List<uintptr_t> *getAvatarColliders() {
        static uintptr_t offColl = getOffset("AttackableTarget", "Fields", "m_AvatarColliderList");
        uintptr_t ptr = (uintptr_t)this + offColl;
        return Tools::IsPtrValid((void*)ptr) ? *(List<uintptr_t>**)ptr : nullptr;
    }

    void getHealthInfo(float &currentHP, float &maxHP) {
        // Validate every computed address: on recycled (freed but mapped) pawns
        // the object pointer passes IsPtrValid while fields are garbage.
        uintptr_t base = (uintptr_t)this + Class_Pawn_m_PlayerInfo;
        uintptr_t pInfo = Tools::IsPtrValid((void*)base) ? *(uintptr_t*)base : 0;
        if (Tools::IsPtrValid((void*)pInfo)) {
            uintptr_t aH = pInfo + Class_AttackableTarget_m_Health;
            uintptr_t aM = pInfo + Class_AttackableTarget_m_MaxHealth;
            if (Tools::IsPtrValid((void*)aH) && Tools::IsPtrValid((void*)aM)) {
                currentHP = *(float*)aH;
                maxHP = *(float*)aM;
                return;
            }
        }
        currentHP = 100.0f;
        maxHP = 100.0f;
    }

    void applyHitboxModification(int typeVal, float sizeVal) {
        auto avatarCollider = getAvatarColliders();
        if (!Tools::IsPtrValid(avatarCollider)) return;

        auto items = avatarCollider->getItems();
        int collSize = avatarCollider->getSize();
        
        if (Tools::IsPtrValid(items) && collSize > 0 && collSize < 50) {
            for (int i = 0; i < collSize; i++) {
                uintptr_t avaC = items[i];
                // Freed colliders after a match ends look valid to IsPtrValid
                // only if mapped — validate each entry AND the write targets.
                if (!avaC || !Tools::IsPtrValid((void*)avaC)) continue;
                if (!Tools::IsPtrValid((void*)(avaC + 0x20)) || !Tools::IsPtrValid((void*)(avaC + 0x14))) continue;
                *(int*)(avaC + 0x20) = typeVal;
                *(float*)(avaC + 0x14) = sizeVal;
            }
        }
    }
};

class PlayerInfo {
public:
    PlayerInfo *m_PlayerInfo() {
        if (!Class_Pawn_m_PlayerInfo) return nullptr;
        uintptr_t ptr = (uintptr_t)this + Class_Pawn_m_PlayerInfo;
        return Tools::IsPtrValid((void*)ptr) ? *(PlayerInfo **)ptr : nullptr;
    }
    
    String *m_NickName() {
        if (!Class_PlayerInfo_m_NickName) return nullptr;
        uintptr_t ptr = (uintptr_t)this + Class_PlayerInfo_m_NickName;
        return Tools::IsPtrValid((void*)ptr) ? *(String **)ptr : nullptr;
    }
};

// ==========================================
// BASE GAME & GAMEPLAY WRAPPERS
// ==========================================
class GameInfo {
public:
    bool m_IsInPrepareCountDown() {
        if (!Tools::IsPtrValid(this)) return false;

        uintptr_t offset = getOffset("GameInfo", "Fields", "m_IsInPrepareCountDown");
        if (offset == 0) return false; 

        return *(bool*)((uintptr_t)this + offset);
    }
};

class BaseGame {
public:
    List<Pawn*>* enemyPawn() {
        if (!Tools::IsPtrValid(this)) return nullptr;
        if (!Class_BaseGame_EnemyPawns) return nullptr;

        uintptr_t ptr = (uintptr_t)this + Class_BaseGame_EnemyPawns;
        
        // Correct: this reads a pointer to the List object
        return Tools::IsPtrValid((void*)ptr) ? *(List<Pawn*>**)ptr : nullptr;
    }
    
    GameInfo* m_GameInfo() {
        if (!Tools::IsPtrValid(this)) return nullptr;

        uintptr_t offset = getOffset("BaseGame", "Fields", "m_GameInfo");
        if (offset == 0) return nullptr;

        uintptr_t ptr = (uintptr_t)this + offset;
        
        return Tools::IsPtrValid((void*)ptr) ? *(GameInfo**)ptr : nullptr;
    }
};

class MatchGame : public BaseGame {
public:
    bool get_IsMatchGame() {
        auto getMatch = (bool (*)(MatchGame*))gOff["MatchGame_get_IsMatchGame"];
        // gOff[] inserts 0 for missing keys: calling it would jump to null.
        if (!getMatch || !Tools::IsPtrValid((void*)getMatch)) return false;
        return getMatch(this);
    }
};

class GamePlay {
	public:
	
	static Pawn *get_LocalPawn() {
		auto _GamePlay__get_LocalPawn = (Pawn *(*)()) (Class_Gameplay_get_LocalPawn);
        if (Tools::IsPtrValid((void *) _GamePlay__get_LocalPawn)) {
		return _GamePlay__get_LocalPawn();
        }
        return nullptr;
	}
	
	static MatchGame *get_MatchGame() {
		auto _GamePlay__get_MatchGame = (MatchGame *(*)()) (Class_Gameplay_get_MatchGame);
        if (Tools::IsPtrValid((void *) _GamePlay__get_MatchGame)) {
		return _GamePlay__get_MatchGame();
        }
        return nullptr;
	}
};



#define SLEEP_TIME (1000LL / 60LL)

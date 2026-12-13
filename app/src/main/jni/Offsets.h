// OxF4DED merged Offsets.h — base: ShadowNew core/Offsets.h (updated) + Ox compat layer
// - GetValidMethods/Fields: retry 10x100ms (Shadow) imbes na infinite sleep(1) (Ox luma)
// - wait for m_unity sa simula ng hooking()
// - bagong offsets: BipTransform/GetChild/childCount/Object_get_name/BipedNaming, m_IsAIController,
//   BRProfessionChip/BRWeaponConfig, DroppedPickUpMgr, Time, FrameRate, Skiing, FireRadius, Gravity,
//   Skydiving Tick, EnvironmentUtils, WeaponPromote, AvatarPlayFeedBackHUDMachine, bone fields, etc.
// - ImGui touch RVAs: tingnan ImGuiRqd.h (Garena 0x5057E18 / KR 0x4E70E30)
#include <thread>
#include <chrono>


std::unordered_map<std::string, uintptr_t> gOff;

uintptr_t Class_Camera_get_main;
uintptr_t Class_Camera_WorldToScreenPoint;
uintptr_t Class_Component_get_transform;
uintptr_t Class_Component_get_gameObject;
uintptr_t Class_Transform_get_position;
uintptr_t Class_Transform_get_eulerAngles;
uintptr_t Class_Gameplay_get_MatchGame;
uintptr_t Class_Gameplay_get_baseGame;
uintptr_t Class_Gameplay_get_LocalPawn;
uintptr_t Class_Pawn_get_IsFiring;
uintptr_t Class_Pawn_IsAiming;
uintptr_t Class_Pawn_get_TriggerQuickKnife;
uintptr_t Class_Pawn_set_AimRotation;
uintptr_t Class_Pawn_get_MapShowRotation;
uintptr_t Class_MatchGame_get_DroppedPickUpMgr;

uintptr_t Class_Pawn_get_LastPawnPos;
uintptr_t Class_Pawn_get_HeadPosition;
uintptr_t Class_Pawn_GetBipTransform;
uintptr_t Class_Transform_GetChild;
uintptr_t Class_Transform_get_childCount;
uintptr_t Class_Object_get_name;
uintptr_t Class_BipedNaming_GetBoneType;
uintptr_t Class_BipedNaming_GetBoneSide;
uintptr_t Class_Pawn_get_PlayerName;
uintptr_t Class_Pawn_get_TeamSeatId;
uintptr_t PlayerVisibleC;

//=========={ FIELDS }================
uintptr_t Class_Pawn_m_PlayerInfo;
uintptr_t Class_PlayerInfo_m_IsPlayerDead;
uintptr_t Class_PlayerInfo_m_NickName;
uintptr_t Class_AttackableTarget_m_AttackableInfo;
uintptr_t Class_AttackableTarget_m_Health;
uintptr_t Class_AttackableTarget_m_MaxHealth;
uintptr_t Class_BaseGame_m_AllVehicles;
uintptr_t Class_Pawn__get_TeamSeatId;
uintptr_t Class_AttackableTarget_m_ExtraHealth;
uintptr_t Class_AttackableTarget_m_MaxExtraHealth;
uintptr_t Class_Pawn_m_IsBot;
uintptr_t Class_Pawn_m_IsAlive;
uintptr_t Class_Pawn_m_Mesh;
uintptr_t Class_Pawn_m_HeadBone;
uintptr_t Class_Pawn_m_IsAIController;
uintptr_t Class_Pawn_IsFadeOut;
uintptr_t Class_BaseGame_EnemyPawns;
uintptr_t get_AimRotation;
uintptr_t CreateBulletLine;
uintptr_t CreateBulletProjectile;


uintptr_t ExecutionConfConfigAddress;
uintptr_t Item2InventoryAddress;
uintptr_t RoleBaseCharacterAddress;
uintptr_t WeaponCamoAddress;
uintptr_t WeaponConfAddress;
uintptr_t WeaponConfExtraAddress;
uintptr_t WeaponFireEffectAddress;
uintptr_t CharacterModelAddress;
uintptr_t BRDeadboxSkinAddress;
uintptr_t BRDropPlaneSkinAddress;
uintptr_t WeaponAssetGroupAddress;
uintptr_t MythicArmorConfigAddress;
uintptr_t MythicSightConfigAddress;
uintptr_t KillEffectItemConfConfigAddress;
uintptr_t WeaponSkinAddress;
uintptr_t ItemResourceAddress;
uintptr_t RoleConfAddress;
uintptr_t RoleSkinAddress;
uintptr_t RolePackConfAddress;
uintptr_t AvatarColliderAddress;
uintptr_t WeaponCamosAddress;
uintptr_t ExecutionConfAddress;
uintptr_t BREquipmentSkinAddress;
uintptr_t VehicleSkinConfAddress;
uintptr_t WeaponConfName;
uintptr_t GetDropPlaneName;
uintptr_t GetNameRoleSkin;
uintptr_t GetRoleConfName;
uintptr_t GetNameCamoSkin;
uintptr_t VSget_Name;
uintptr_t GetDeadBoxIDAddress;
uintptr_t GetWeaponType;
uintptr_t VSget_IsBaseVehicle;
uintptr_t IT2get_WeaponName;
uintptr_t BRMedicineConfigAddress;
uintptr_t GetCurrentWeaponKillEffect;
uintptr_t GetWeaponId;
uintptr_t LethalAndTacticalAddress;
uintptr_t lethGetName;
uintptr_t WeaponIniDataAddress;
uintptr_t get_CurrentWeapon;


uintptr_t espname1;
uintptr_t espname2;
uintptr_t espname3;
uintptr_t espname4;
uintptr_t redwall;
uintptr_t advanceuav;
uintptr_t norecoil;
uintptr_t noreload1;
uintptr_t noreload2;
uintptr_t nospread1;
uintptr_t nospread2;
uintptr_t nospread3;
uintptr_t noshake;
uintptr_t shotcost;
uintptr_t unliammo;
uintptr_t noscope;
uintptr_t fswitch1;
uintptr_t fswitch2;
uintptr_t hitbox1;
uintptr_t fshot1;
uintptr_t fshot2;
uintptr_t fshot3;
uintptr_t nover;
uintptr_t wrange;
uintptr_t lslide1;
uintptr_t shack1;
uintptr_t shack2;
uintptr_t fswim;
uintptr_t aprach;
uintptr_t jbslide;
uintptr_t jjtime;
uintptr_t antiflash;
uintptr_t wkenetic;
uintptr_t dive1;
uintptr_t dive2;
uintptr_t dive3;
uintptr_t dive4;
uintptr_t dive5;
uintptr_t btrack1;
uintptr_t btrack2;
uintptr_t fhj;
uintptr_t saim1;
uintptr_t sprint;
uintptr_t consume;
uintptr_t skip1;
uintptr_t wallhack;
uintptr_t underwater;
uintptr_t crosshair1;
uintptr_t crosshair2;
uintptr_t crosshair3;
uintptr_t spectate;
uintptr_t spectate1;
uintptr_t skinunlock;
uintptr_t customframerate;
uintptr_t FastSnowB1[10];



uintptr_t GetValidMethods(const char* clazz, const char* method, int maxRetries = 10) {
    uintptr_t off = getOffset(clazz, "Methods", method);
    
    int retries = 0;
    while (off == 0 && retries < maxRetries) {
        // Mag-pause ng 100ms sa halip na 1 buong segundo
        std::this_thread::sleep_for(std::chrono::milliseconds(100));
        off = getOffset(clazz, "Methods", method);
        retries++;
    }
    
    return off; // Magre-return ng tamang address O 0 kapag sumuko na sa retries
}

uintptr_t GetValidFields(const char* clazz, const char* field, int maxRetries = 10) {
    uintptr_t off = getOffset(clazz, "Fields", field);
    
    int retries = 0;
    while (off == 0 && retries < maxRetries) {
        std::this_thread::sleep_for(std::chrono::milliseconds(100));
        off = getOffset(clazz, "Fields", field);
        retries++;
    }
    
    return off;
}


bool hooking() {
    
while (!m_unity) {
    sleep(1);
}

Class_Camera_get_main = m_unity + GetValidMethods("Camera","get_main"); //public static Camera get_main() { }; //RVA:
Class_Camera_WorldToScreenPoint = m_unity + GetValidMethods("Camera","WorldToScreenPoint"); //public Vector3 WorldToScreenPoint(Vector3 position) { }; //RVA:
Class_Component_get_transform = m_unity + GetValidMethods("Component","get_transform"); //public Transform get_transform() { }; //RVA:
Class_Component_get_gameObject = m_unity + GetValidMethods("Component","get_gameObject"); //public GameObject get_gameObject() { }; //RVA:
Class_Transform_get_position = m_unity + GetValidMethods("Transform","get_position"); //public Vector3 get_position() { }; //RVA:
Class_Transform_get_eulerAngles = m_unity + GetValidMethods("Transform","get_eulerAngles"); //public Vector3 get_eulerAngles() { }; //RVA:
Class_Gameplay_get_MatchGame = m_unity + GetValidMethods("GamePlay","get_MatchGame"); //public static MatchGame get_MatchGame() { }; //RVA: 
gOff["MatchGame_get_IsMatchGame"] = m_unity + GetValidMethods("MatchGame","get_IsMatchGame"); //public static MatchGame get_MatchGame() { }; //RVA: 
Class_Gameplay_get_baseGame = m_unity + GetValidMethods("GamePlay","get_Game"); //public static MatchGame get_MatchGame() { }; //RVA: 
Class_Gameplay_get_LocalPawn = m_unity + GetValidMethods("GamePlay","get_LocalPawn"); //public static Pawn get_LocalPawn() { }; //RVA: 
Class_Pawn_get_IsFiring = m_unity + GetValidMethods("Pawn","get_IsFiring"); //public bool get_IsFiring() { }; //RVA:
Class_Pawn_IsAiming = m_unity + GetValidMethods("Pawn","IsAiming"); //public bool IsAiming() { }; //RVA:
Class_Pawn_get_TriggerQuickKnife = m_unity + GetValidMethods("Pawn","get_TriggerQuickKnife"); //public bool get_TriggerQuickKnife() { }; //RVA:
gOff["Class_Pawn_set_AimRotation"] = m_unity + GetValidMethods("Pawn","set_AimRotation"); //public virtual void set_AimRotation(Quaternion value) { }; //RVA:
Class_Pawn_get_MapShowRotation = m_unity + GetValidMethods("Pawn","get_MapShowRotation"); //public virtual Quaternion get_MapShowRotation() { }; //RVA:
Class_MatchGame_get_DroppedPickUpMgr = m_unity + GetValidMethods("MatchGame","get_DroppedPickUpMgr"); //public BRDroppedPickUpMgr get_DroppedPickUpMgr() { }; //RVA:
Class_Pawn_get_LastPawnPos = m_unity + GetValidMethods("Pawn","get_LastPawnPos"); //public Vector3 get_LastPawnPos() { }; //RVA
Class_Pawn_get_HeadPosition = m_unity + GetValidMethods("Pawn","get_HeadPosition"); //public virtual Vector3 get_HeadPosition() { }; //RVA: 
Class_Pawn_GetBipTransform = m_unity + GetValidMethods("Pawn","GetBipTransform"); //public Transform GetBipTransform() { };
Class_Transform_GetChild = m_unity + GetValidMethods("Transform","GetChild"); //public Transform GetChild(int index) { };
Class_Transform_get_childCount = m_unity + GetValidMethods("Transform","get_childCount"); //public int get_childCount() { };
Class_Object_get_name = m_unity + GetValidMethods("Object","get_name"); //public string get_name() { };
Class_BipedNaming_GetBoneType = m_unity + GetValidMethods("BipedNaming","GetBoneType"); //public static int GetBoneType(string boneName) { };
Class_BipedNaming_GetBoneSide = m_unity + GetValidMethods("BipedNaming","GetBoneSide"); //public static int GetBoneSide(string boneName) { };
Class_Pawn_get_PlayerName = m_unity + GetValidMethods("Pawn","get_PlayerName"); //public virtual string get_PlayerName() { }; //RVA:
Class_Pawn_get_TeamSeatId = m_unity + GetValidMethods("Pawn","get_TeamSeatId"); //public uint get_TeamSeatId() { }; //RVA: 
get_AimRotation = m_unity + GetValidMethods("Pawn","get_AimRotation"); //public virtual Quaternion get_AimRotation() { }; //RVA:
gOff["CreateBulletLine"] = m_unity + GetValidMethods("WeaponFireComponent_Instant","CreateBulletLine"); //protected virtual void CreateBulletLine(Vector3 startPos, Vector3 dir, bool isDualFire) { }; //RVA:
gOff["CreateBulletProjectile"] = m_unity + GetValidMethods("WeaponFireComponent_Instant","CreateBulletProjectile"); //public virtual void CreateBulletProjectile(Vector3 startPos, Vector3 dir, WeaponImpactComponent weaponImpact, int itemID, int flySmokeAssetID, bool enableVirtualStartPos, Vector3 virtualStartPos) { }; //RVA:

//================== NEW ADDED OFFSETS =========================
gOff["Item2InventoryAddress"] = GetValidMethods("Item2InventoryConfig","_ctor");
gOff["WeaponCamoAddress"] = GetValidMethods("WeaponCamosConfig","_ctor");
gOff["WeaponConfAddress"] = GetValidMethods("WeaponConfConfig","_ctor");
gOff["WeaponConfExtraAddress"] = GetValidMethods("WeaponConfExtraConfig","_ctor");
gOff["WeaponFireEffectAddress"] = GetValidMethods("WeaponFireEffectConfigConfig","_ctor");
gOff["CharacterModelAddress"] = GetValidMethods("CharacterModelConfig","_ctor");
gOff["BRDeadboxSkinAddress"] = GetValidMethods("BRDeadboxSkinConfig","_ctor");
gOff["BRDropPlaneSkinAddress"] = GetValidMethods("BRDropPlaneSkinConfig","_ctor");
gOff["WeaponAssetGroupAddress"] = GetValidMethods("WeaponAssetGroupConfConfig","_ctor");
gOff["MythicArmorConfigAddress"] = GetValidMethods("MythicArmorConfig","_ctor");
gOff["MythicSightConfigAddress"] = GetValidMethods("MythicSightConfig","_ctor");
gOff["KillEffectItemConfConfigAddress"] = GetValidMethods("KillEffectItemConfConfig","_ctor");
gOff["WeaponSkinAddress"] = GetValidMethods("WeaponSkinConfig","_ctor");
gOff["ItemResourceAddress"] = GetValidMethods("ItemResourceConfig","_ctor");
gOff["RoleConfAddress"] = GetValidMethods("RoleConfConfig","_ctor");
gOff["RoleBaseCharacterAddress"] = GetValidMethods("RoleBaseCharacterConfig","_ctor");
gOff["RoleSkinAddress"] = GetValidMethods("RoleSkinConfig","_ctor");
gOff["RolePackConfAddress"] = GetValidMethods("RolePackConfConfig","_ctor");
gOff["AvatarColliderAddress"] = GetValidMethods("AvatarCollider","_ctor");
gOff["ExecutionConfAddress"] = GetValidMethods("ExecutionConfConfig","_ctor");
gOff["BREquipmentSkinAddress"] = GetValidMethods("BREquipmentSkinConfig","_ctor");
gOff["BRProfessionChipAddress"] = GetValidMethods("BRProfessionChipConfig","_ctor");
gOff["BRProfessionChipSkinAddress"] = GetValidMethods("BRProfessionChipSkinConfig","_ctor");
gOff["VehicleSkinConfAddress"] = GetValidMethods("VehicleSkinConfConfig","_ctor");
gOff["BRMedicineConfigAddress"] = GetValidMethods("BRMedicineConfig","_ctor");
gOff["LethalAndTacticalAddress"] = GetValidMethods("LethalAndTacticalConfConfig","_ctor");
gOff["WeaponIniDataAddress"] = GetValidMethods("WeaponIniData","_ctor");
gOff["BRWeaponConfigAddress"] = GetValidMethods("BRWeaponConfig","_ctor");


WeaponConfName = m_unity + GetValidMethods("WeaponConfConfig","get_Name");
GetDropPlaneName = m_unity + GetValidMethods("BRDropPlaneSkinConfig","get_Name");
GetNameRoleSkin = m_unity + GetValidMethods("RoleSkinConfig","get_Name");
GetRoleConfName = m_unity + GetValidMethods("RoleConfConfig","get_Name");
GetNameCamoSkin = m_unity + GetValidMethods("WeaponCamosConfig","get_Name");
VSget_Name = m_unity + GetValidMethods("VehicleSkinConfConfig","get_Name");
lethGetName = m_unity + GetValidMethods("LethalAndTacticalConfConfig","get_Name");
gOff["BRDeadboxSkinConfig_get_Name"] = m_unity + GetValidMethods("BRDeadboxSkinConfig","get_Name");
gOff["BREquipmentSkinConfig_get_Name"] = m_unity + GetValidMethods("BREquipmentSkinConfig","get_Name");
gOff["BrProfessionChipSkinInfo_get_IsUnlock"] = m_unity + GetValidMethods("BrProfessionChipSkinInfo","get_IsUnlock");

GetDeadBoxIDAddress = m_unity + GetValidMethods("RoleConfConfig","GetDeadBoxID");
GetWeaponType = m_unity + GetValidMethods("WeaponConfConfig","get_WeaponType");
VSget_IsBaseVehicle = m_unity + GetValidMethods("VehicleSkinConfConfig","get_IsBaseVehicle");
IT2get_WeaponName = m_unity + GetValidMethods("Item2InventoryConfig","get_WeaponName");
get_CurrentWeapon = m_unity + GetValidMethods("Pawn","get_CurrentWeapon");
GetWeaponId = m_unity + GetValidMethods("Weapon","GetWeaponId");


 // ---- OxF4DED compat: mirror gOff (RVA) into legacy globals (absolute) ----
 // Ox code uses globals like Item2InventoryAddress directly; Shadow stores RVA in gOff.
 // Keep both working: global = m_unity + gOff[RVA].
 Item2InventoryAddress = m_unity + gOff["Item2InventoryAddress"];
 WeaponCamoAddress = m_unity + gOff["WeaponCamoAddress"];
 WeaponConfAddress = m_unity + gOff["WeaponConfAddress"];
 WeaponConfExtraAddress = m_unity + gOff["WeaponConfExtraAddress"];
 WeaponFireEffectAddress = m_unity + gOff["WeaponFireEffectAddress"];
 CharacterModelAddress = m_unity + gOff["CharacterModelAddress"];
 BRDeadboxSkinAddress = m_unity + gOff["BRDeadboxSkinAddress"];
 BRDropPlaneSkinAddress = m_unity + gOff["BRDropPlaneSkinAddress"];
 WeaponAssetGroupAddress = m_unity + gOff["WeaponAssetGroupAddress"];
 MythicArmorConfigAddress = m_unity + gOff["MythicArmorConfigAddress"];
 MythicSightConfigAddress = m_unity + gOff["MythicSightConfigAddress"];
 KillEffectItemConfConfigAddress = m_unity + gOff["KillEffectItemConfConfigAddress"];
 WeaponSkinAddress = m_unity + gOff["WeaponSkinAddress"];
 ItemResourceAddress = m_unity + gOff["ItemResourceAddress"];
 RoleConfAddress = m_unity + gOff["RoleConfAddress"];
 RoleBaseCharacterAddress = m_unity + gOff["RoleBaseCharacterAddress"];
 RoleSkinAddress = m_unity + gOff["RoleSkinAddress"];
 RolePackConfAddress = m_unity + gOff["RolePackConfAddress"];
 AvatarColliderAddress = m_unity + gOff["AvatarColliderAddress"];
 WeaponCamosAddress = m_unity + gOff["WeaponCamoAddress"]; // Ox alias
 ExecutionConfAddress = m_unity + gOff["ExecutionConfAddress"];
 ExecutionConfConfigAddress = m_unity + gOff["ExecutionConfAddress"]; // Ox alias
 BREquipmentSkinAddress = m_unity + gOff["BREquipmentSkinAddress"];
 VehicleSkinConfAddress = m_unity + gOff["VehicleSkinConfAddress"];
 BRMedicineConfigAddress = m_unity + gOff["BRMedicineConfigAddress"];
 LethalAndTacticalAddress = m_unity + gOff["LethalAndTacticalAddress"];
 WeaponIniDataAddress = m_unity + gOff["WeaponIniDataAddress"];
 // gOff for these is already absolute (m_unity + ... in Shadow), kaya direct copy:
 Class_Pawn_set_AimRotation = gOff["Class_Pawn_set_AimRotation"];
 CreateBulletLine = gOff["CreateBulletLine"];
 CreateBulletProjectile = gOff["CreateBulletProjectile"];
 GetCurrentWeaponKillEffect = gOff["xGetCurrentWeaponKillEffect"];
 // get_CurrentWeapon/GetWeaponId already set above (m_unity + ...); keep as-is
 // Ox legacy arrays / extras kept (declared at top of this file via Shadow base + below)

//================== MEMORY OFFSETS =========================
wallhack = GetValidMethods("PlayerPawn","OnReSpawnPlayer");
espname1 = GetValidMethods("GamePlay","get_IsObserver"); // GarenaNew: get_IsMatchObserver removed -> get_IsObserver (0x8018AE8). Fallback keeps old name for older dumps.
if (!espname1) espname1 = GetValidMethods("GamePlay","get_IsMatchObserver"); // legacy fallback
espname2 = GetValidMethods("GameInfo","SameTeamFromInfo"); //public override bool SameTeamFromInfo(PlayerInfo player1, PlayerInfo player2) { }; //RVA:
espname3 = GetValidMethods("GameInfo","SameTeamFromPawn"); //public override bool SameTeamFromPawn(Pawn pawn1, Pawn pawn2) { }; //RVA:
espname4 = GetValidMethods("GameInfo","SameTeamFromParameters"); //public override bool SameTeamFromParameters(uint id1, uint id2, int camp1, int camp2) { }; //RVA:
redwall = GetValidMethods("PlayerInfo","get_IsInEM3Eye"); // public bool get_IsInEM3Eye() { }; //RVA: 0x87871D4
advanceuav = GetValidMethods("GameInfo","get_AdvanceUAVEnabled"); // public virtual bool ShowFireLocOnRadar() { }; //RVA: 0x90708D8
norecoil = GetValidMethods("WeaponFireComponent_Instant","GetScaleRecoil"); // private float GetScaleRecoil() { }; //RVA: 0x9FE9618
noreload1 = GetValidMethods("WeaponFireComponent","get_ChangeClipTime"); // public float get_ChangeClipTime() { }; //RVA: 0x890F0D4
noreload2 = GetValidMethods("WeaponFireComponent","get_ChangeClipLoopTime"); // public float get_ChangeClipLoopTime() { }; //RVA: 0x890F3E0
nospread1 = GetValidMethods("WeaponFireComponent_Instant","MinInaccuracy"); // public float MinInaccuracy() { }; //RVA: 0x9FE7720
nospread2 = GetValidMethods("WeaponFireComponent_Instant","MaxInaccuracy"); // public virtual float MaxInaccuracy() { }; //RVA: 0x9FF507C
nospread3 = GetValidMethods("WeaponFireComponent_Instant","DisperseBase"); // public virtual float DisperseBase() { }; //RVA: 0x9FF54E4
noshake = GetValidMethods("PlayerCamera","UpdateCameraShake"); // private void UpdateCameraShake() { }; //RVA: 0x873AAA4
shotcost = GetValidMethods("Weapon","get_ShotCost"); // public int get_ShotCost() { }; //RVA: 0xA28C284
unliammo = GetValidMethods("WeaponFireComponent","get_infiniteCarriedAmmo"); // public bool get_infiniteCarriedAmmo() { }; //RVA: 0x8913914
noscope = GetValidMethods("Weapon","get_AimingTime"); // public float get_AimingTime() { }; //RVA: 0xA28A604
fswitch1 = GetValidMethods("Weapon","get_EquipTime"); // public float get_EquipTime() { }; //RVA: 0xA28CF54
fswitch2 = GetValidMethods("Weapon","get_UnequipTime"); // public float get_UnequipTime() { }; //RVA: 0xA28D16C
fshot1 = GetValidMethods("WeaponFireComponent","GetCurrentFireInterval"); // public virtual float get_FireInterval() { }; //RVA: 0x890DAF4
fshot2 = GetValidMethods("Weapon","get_DelaySprintFire"); // public float get_DelaySprintFire() { }; //RVA: 0xA2DA1F4
fshot3 = GetValidMethods("WeaponFireComponent","get_FireBoltTime"); // public float get_FireBoltTime() { }; //RVA: 0x88F1A30
nover = GetValidMethods("WeaponFireComponent","get_CoolDownCDTime"); // public float get_CoolDownCDTime() { }; //RVA: 0x8910C00
wrange = GetValidMethods("Weapon","get_WeaponRange"); // public float get_WeaponRange() { }; //RVA: 0xA28E0C8
lslide1 = GetValidMethods("SlideTackleComponent","get_SlideTackleSpeed"); // public float get_SlideTackleSpeed() { }; //RVA: 0x9BDBB8C
shack1 = GetValidMethods("Pawn","GetWeaponMoveScale"); // public virtual float GetWeaponMoveScale() { }; //RVA: 0x908A688
shack2 = GetValidMethods("Pawn","CalcFinalMoveScale"); // protected virtual float CalcFinalMoveScale() { }; //RVA: 0x908A95C
fswim = GetValidMethods("PlayerPawn","CalcSwimmingSpeedScale"); // protected float CalcSwimmingSpeedScale() { }; //RVA: 0x91ED174
aprach = GetValidMethods("SkydivingPhysics","OpenParachute"); // public void OpenParachute(bool isAuto) { }; //RVA: 0x9BBA1B4
wkenetic = GetValidMethods("Pawn","get_IsKineticArmor"); // public bool get_IsKineticArmor() { }; //RVA: 0x906CB14
dive1 = GetValidMethods("SkydivingPhysics","get_AccelerationForward"); // public float get_AccelerationForward() { }; //RVA: 0x9BC6D64
dive2 = GetValidMethods("SkydivingPhysics","get_MaxVelocityForward"); // public float get_MaxVelocityForward() { }; //RVA: 0x9BC6DC4
dive3 = GetValidMethods("SkydivingPhysics","get_AccelerationForwardSpeedUp"); // public float get_AccelerationForwardSpeedUp() { }; //RVA: 0x9BC6E24
dive4 = GetValidMethods("SkydivingPhysics","get_MaxVelocityForwardSpeedUp"); // public float get_MaxVelocityForwardSpeedUp() { }; //RVA: 0x9BC6E84
dive5 = GetValidMethods("SkydivingPhysics","get_MaxVelocityForwardSpeedDown"); // public float get_MaxVelocityForwardSpeedDown() { }; //RVA: 0x9BC6EE4
fhj = GetValidMethods("Pawn","get_FHJLockTargetTimeFactor"); // public float get_FHJLockTargetTimeFactor() { }; //RVA: 0x90BA668
saim1 = GetValidMethods("PlayerController","GetAssitAimSpeed"); // protected virtual float GetAssitAimSpeed(Vector3 assistCentorPos, float assistDis, float dis, float angle, bool isPVE, bool gamepadInput) { }; //RVA: 0x875B248
sprint = GetValidMethods("Pawn","CalcPhysWalkingMaxMoveSpeed"); // protected virtual float CalcPhysWalkingMaxMoveSpeed() { }; //RVA: 0x90F09A4
underwater = GetValidMethods("Pawn","GetCurrentDistToWaterSurface"); // protected virtual float GetCurrentDistToWaterSurface() { }; //RVA: 0x908AC20
skip1 = GetValidMethods("TutorialManager","IsTutorialFinished"); // public bool IsTutorialFinished(int inType) { }; //RVA: 0x8AC5330
skinunlock = GetValidMethods("BlueprintWeaponInfo","IsUnlocked"); // public bool IsUnlocked() { }; //RVA: 0x59FF838
customframerate = GetValidMethods("SystemSetting","SetUltraFrameRateDeviceInfo"); // public void SetUltraFrameRateDeviceInfo(bool enableUltraFrameRate, int ultraFrameRate, int ultraFrameRateBR, int ultraFrameRateQualityLimit, bool customizedFrameRate) { }; //RVA: 0x882FEBC

gOff["kisPawninsight"] = m_unity + GetValidMethods("AIController","IsPawnInSight");
gOff["kget_Controller"] = m_unity + GetValidMethods("Pawn","get_Controller");
gOff["kFixedUpdate"] = m_unity + GetValidMethods("Pawn","FixedUpdate");
gOff["kAssetDownloadBtnTemplate"] = m_unity + GetValidMethods("AssetDownloadBtnTemplate","_ctor");
gOff["kshowDemoAnim"] = m_unity + GetValidMethods("FeedBackHUD","ShowDemoAnim");
gOff["kPlayFeedback"] = m_unity + GetValidMethods("FeedBackHUD","PlayFeedBack");
gOff["kSetCardInfo"] = m_unity + GetValidMethods("CallingCardHUD","SetCardInfo");
gOff["kshowCallingCard"] = m_unity + GetValidMethods("CallingCardHUD","ShowCallingCard");
gOff["kKillMsgBind"] = m_unity + GetValidMethods("KillMessageCell","Bind");
gOff["CamoSkins"] = m_unity + GetValidMethods("WeaponCamosConfig","get_Name");

Class_Pawn_m_PlayerInfo                         = GetValidFields("Pawn","m_PlayerInfo"); //protected PlayerInfo m_PlayerInfo;
Class_Pawn_m_IsBot                              = GetValidFields("Pawn","m_IsBot"); //private bool m_IsBot;
Class_Pawn_m_IsAlive                            = GetValidFields("Pawn","m_IsAlive"); //protected bool m_IsAlive;
Class_Pawn_m_Mesh                               = GetValidFields("Pawn","m_Mesh"); //protected Transform m_Mesh;
Class_Pawn_m_HeadBone                           = GetValidFields("Pawn","m_HeadBone"); //protected Transform m_HeadBone;
Class_Pawn_m_IsAIController                     = GetValidFields("Pawn","m_IsAIController"); //private bool m_IsAIController; // 0x618 (dump-verified)
Class_PlayerInfo_m_NickName                     = GetValidFields("PlayerInfo","m_NickName"); //protected string m_NickName;
Class_AttackableTarget_m_Health                 = GetValidFields("AttackableTargetInfo","m_Health"); //protected float m_Health; 
Class_AttackableTarget_m_MaxHealth              = GetValidFields("AttackableTargetInfo","m_MaxHealth"); //protected float m_MaxHealth;
Class_BaseGame_EnemyPawns                       = GetValidFields("BaseGame","EnemyPawns"); //private readonly PawnList EnemyPawns;
Class_Pawn_IsFadeOut                            = GetValidFields("Pawn","IsFadeOut"); //private readonly PawnList EnemyPawns;

gOff["m_Velocity"]                           = GetValidFields("Pawn","m_Velocity"); //protected Transform m_HeadBone;
gOff["m_SpineBone"]                           = GetValidFields("PlayerPawn","m_SpineBone"); //protected Transform m_HeadBone;
gOff["m_NeckBone"]                           = GetValidFields("PlayerPawn","m_NeckBone"); //protected Transform m_HeadBone;
gOff["m_HipsBone"]                           = GetValidFields("PlayerPawn","m_HipsBone"); //protected Transform m_HeadBone;
gOff["m_LeftAnkleBone"]                      = GetValidFields("PlayerPawn","m_LeftAnkleBone"); //protected Transform m_LeftAnkleBone;
gOff["m_RightAnkleBone"]                     = GetValidFields("PlayerPawn","m_RightAnkleBone"); //protected Transform m_RightAnkleBone;


gOff["k_assetID"] = GetValidFields("AssetDownloadBtnTemplate","_assetID");
gOff["kgoodID"] = GetValidFields("AssetDownloadBtnTemplate","goodID");
gOff["km_InSlideTackle"] = GetValidFields("Pawn","m_InSlideTackle");
gOff["km_IsJumpingUp"] = GetValidFields("Pawn","m_IsJumpingUp");
gOff["MagicBullet"] = GetValidFields("AttackableTarget","m_AvatarColliderList");
gOff["kWeaponID"] = GetValidFields("KillMessageData","WeaponID");
gOff["kbaseWeaponID"] = GetValidFields("LoadoutWeaponsController","m_BaseWeaponId");
gOff["kAutoAssistCD"] = GetValidFields("Weapon","m_AutoAssistAimRatesAiming");
gOff["kautoLocktime"] = GetValidFields("Weapon","m_AutoLockTime");
gOff["kShowFreeViewOcclustionEffect"] = GetValidMethods("PlayerPawn","ShowFreeViewOcclustionEffect");

gOff["xWeaponPartAssetGroupConfig"] = GetValidMethods("WeaponPartAssetGroupConfig","_ctor");
gOff["xGunFlameItemConfConfig"] = GetValidMethods("GunFlameItemConfConfig","_ctor");
gOff["xLoadoutWeaponsController"] = m_unity + GetValidMethods("LoadoutWeaponsController","_ctor");
gOff["xGetCurrentWeaponKillEffect"] = m_unity + GetValidMethods("WeaponPromotionInfo","GetCurrentWeaponKillEffect");
gOff["xGetCurrentWeaponFireEffect"] = m_unity + GetValidMethods("WeaponPromotionInfo","GetCurrentWeaponFireEffect");

gOff["GetItemSpriteName"] = m_unity + GetValidMethods("ItemResourceConfig","GetItemSpriteName");
gOff["DroppedPickUpMgr_mCurrentDic"] = GetValidFields("OpenWorldDroppedPickUpMgr","mCurrentDic"); // Dictionary<int, OpenWorldDroppedPickUpData> @0x130
gOff["DroppedPickUpMgr_mItemDataDic"] = GetValidFields("OpenWorldDroppedPickUpMgr","mItemDataDic"); // @0xB8, fallback

gOff["TickOpenWorldDroppedPickUpMgr"] = m_unity + GetValidMethods("OpenWorldDroppedPickUpMgr","Tick");
gOff["MaxPickUpHorizontalDistanceSquare"] = GetValidFields("OpenWorldDroppedPickUpMgr","MaxPickUpHorizontalDistanceSquare");
gOff["MaxPickUpVerticalDistance"] = GetValidFields("OpenWorldDroppedPickUpMgr","MaxPickUpVerticalDistance");

gOff["Time_get_deltaTime"] = m_unity + GetValidMethods("Time","get_deltaTime");
gOff["Time_get_fixedDeltaTime"] = m_unity + GetValidMethods("Time","get_fixedDeltaTime");


gOff["GetMaxSupportedFrameRateLevel"] = m_unity + GetValidMethods("SystemSetting","GetMaxSupportedFrameRateLevel");
gOff["GetMaxSupportedFrameRateLevelForDevice"] = m_unity + GetValidMethods("SystemSetting","GetMaxSupportedFrameRateLevelForDevice");
gOff["GetMaxFrameRateLevel"] = m_unity + GetValidMethods("SystemSetting","GetMaxFrameRateLevel");
gOff["IsFramerateCustomizeAvailable"] = m_unity + GetValidMethods("SystemSetting","IsFramerateCustomizeAvailable");
gOff["get_EnableFramerateCustomize"] = m_unity + GetValidMethods("SystemSetting","get_EnableFramerateCustomize");
gOff["CheckFrameRateBlacklist"] = m_unity + GetValidMethods("SystemSetting","CheckFrameRateBlacklist");
gOff["GetUltraFrameRateLevel"] = m_unity + GetValidMethods("SystemSetting","GetUltraFrameRateLevel");
            
gOff["CalcMaxSkiingMoveSpeed"] = m_unity + GetValidMethods("Pawn","CalcMaxSkiingMoveSpeed");
gOff["GetPhysSkisSpeedKPH"] = m_unity + GetValidMethods("Pawn","GetPhysSkisSpeedKPH");
gOff["GetPhysSkisMaxSpeedKPH"] = m_unity + GetValidMethods("Pawn","GetPhysSkisMaxSpeedKPH");
gOff["GetMaxSkiingMoveSpeed"] = m_unity + GetValidMethods("Pawn","GetMaxSkiingMoveSpeed");
gOff["GetSkisSimulateMaxSpeed"] = m_unity + GetValidMethods("Pawn","GetSkisSimulateMaxSpeed");
gOff["GetSkisSimulateMinSpeed"] = m_unity + GetValidMethods("Pawn","GetSkisSimulateMinSpeed");
gOff["GetSkisSimulateDownSpeed"] = m_unity + GetValidMethods("Pawn","GetSkisSimulateDownSpeed");
gOff["GetsSkisSimulateAirGravity"] = m_unity + GetValidMethods("Pawn","GetsSkisSimulateAirGravity");
gOff["GetPhysSkiingSpeedUp"] = m_unity + GetValidMethods("Pawn","GetPhysSkiingSpeedUp");
gOff["GetPhysSkiingMoveMaxSpeed"] = m_unity + GetValidMethods("Pawn","GetPhysSkiingMoveMaxSpeed");

gOff["GetFireRadius"] = m_unity + GetValidMethods("Weapon","GetFireRadius");
gOff["GetFireRadius_Normal"] = m_unity + GetValidMethods("Weapon","GetFireRadius_Normal");

gOff["get_Gravity"] = m_unity + GetValidMethods("SkydivingPhysics","get_Gravity");
gOff["get_GravityMax"] = m_unity + GetValidMethods("SkydivingPhysics","get_GravityMax");

gOff["get_AccelerationForward"] = m_unity + GetValidMethods("SkydivingPhysics","get_AccelerationForward");
gOff["get_MaxVelocityForward"] = m_unity + GetValidMethods("SkydivingPhysics","get_MaxVelocityForward");
gOff["get_AccelerationForwardSpeedUp"] = m_unity + GetValidMethods("SkydivingPhysics","get_AccelerationForwardSpeedUp");
gOff["get_MaxVelocityForwardSpeedUp"] = m_unity + GetValidMethods("SkydivingPhysics","get_MaxVelocityForwardSpeedUp");
gOff["get_MaxVelocityForwardSpeedDown"] = m_unity + GetValidMethods("SkydivingPhysics","get_MaxVelocityForwardSpeedDown");

gOff["SkydivingPhysics_Tick"] = m_unity + GetValidMethods("SkydivingPhysics","Tick");

gOff["SetBRMeshSkyBoxActive"] = m_unity + GetValidMethods("EnvironmentUtils","SetBRMeshSkyBoxActive");

gOff["WeaponPromote"] = m_unity + GetValidMethods("Weapon","get_CacheWeaponPromotionUnlockData");
gOff["GetBestWeaponKillEffect"] = m_unity + GetValidMethods("WeaponPromotionUnlockData","GetBestWeaponKillEffectIngame");

gOff["AvatarPlayFeedBackHUDMachine"] = m_unity + GetValidMethods("AvatarPlayFeedBackHUDMachine","Init");


return true;

}

// Loads ONLY the skin-config RVAs right after the dump cache is built, so the
// hook-independent batch scanner (CallInstance.h) can run even if the full
// hooking() pass stalls. Skipped when the dump cache is empty (avoids the
// retry storm). hooking() later re-sets the same keys (idempotent).
bool LoadSkinOffsetsEarly() {
    if (g_OffsetCache.empty()) return false;

    gOff["Item2InventoryAddress"] = GetValidMethods("Item2InventoryConfig","_ctor");
    gOff["WeaponCamoAddress"] = GetValidMethods("WeaponCamosConfig","_ctor");
    gOff["WeaponConfAddress"] = GetValidMethods("WeaponConfConfig","_ctor");
    gOff["WeaponConfExtraAddress"] = GetValidMethods("WeaponConfExtraConfig","_ctor");
    gOff["WeaponFireEffectAddress"] = GetValidMethods("WeaponFireEffectConfigConfig","_ctor");
    gOff["CharacterModelAddress"] = GetValidMethods("CharacterModelConfig","_ctor");
    gOff["BRDeadboxSkinAddress"] = GetValidMethods("BRDeadboxSkinConfig","_ctor");
    gOff["BRDropPlaneSkinAddress"] = GetValidMethods("BRDropPlaneSkinConfig","_ctor");
    gOff["WeaponAssetGroupAddress"] = GetValidMethods("WeaponAssetGroupConfConfig","_ctor");
    gOff["MythicArmorConfigAddress"] = GetValidMethods("MythicArmorConfig","_ctor");
    gOff["MythicSightConfigAddress"] = GetValidMethods("MythicSightConfig","_ctor");
    gOff["KillEffectItemConfConfigAddress"] = GetValidMethods("KillEffectItemConfConfig","_ctor");
    gOff["WeaponSkinAddress"] = GetValidMethods("WeaponSkinConfig","_ctor");
    gOff["ItemResourceAddress"] = GetValidMethods("ItemResourceConfig","_ctor");
    gOff["RoleConfAddress"] = GetValidMethods("RoleConfConfig","_ctor");
    gOff["RoleBaseCharacterAddress"] = GetValidMethods("RoleBaseCharacterConfig","_ctor");
    gOff["RoleSkinAddress"] = GetValidMethods("RoleSkinConfig","_ctor");
    gOff["RolePackConfAddress"] = GetValidMethods("RolePackConfConfig","_ctor");
    gOff["ExecutionConfAddress"] = GetValidMethods("ExecutionConfConfig","_ctor");
    gOff["BREquipmentSkinAddress"] = GetValidMethods("BREquipmentSkinConfig","_ctor");
    gOff["BRProfessionChipAddress"] = GetValidMethods("BRProfessionChipConfig","_ctor");
    gOff["BRProfessionChipSkinAddress"] = GetValidMethods("BRProfessionChipSkinConfig","_ctor");
    gOff["VehicleSkinConfAddress"] = GetValidMethods("VehicleSkinConfConfig","_ctor");
    gOff["BRMedicineConfigAddress"] = GetValidMethods("BRMedicineConfig","_ctor");
    gOff["LethalAndTacticalAddress"] = GetValidMethods("LethalAndTacticalConfConfig","_ctor");
    gOff["WeaponIniDataAddress"] = GetValidMethods("WeaponIniData","_ctor");
    gOff["BRWeaponConfigAddress"] = GetValidMethods("BRWeaponConfig","_ctor");
    gOff["xWeaponPartAssetGroupConfig"] = GetValidMethods("WeaponPartAssetGroupConfig","_ctor");
    gOff["xGunFlameItemConfConfig"] = GetValidMethods("GunFlameItemConfConfig","_ctor");
    gOff["kAssetDownloadBtnTemplate"] = m_unity + GetValidMethods("AssetDownloadBtnTemplate","_ctor");
    gOff["k_assetID"] = GetValidFields("AssetDownloadBtnTemplate","_assetID");
    gOff["kgoodID"] = GetValidFields("AssetDownloadBtnTemplate","goodID");

    return true;
}



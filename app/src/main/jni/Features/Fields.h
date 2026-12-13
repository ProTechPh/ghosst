#include "SafeSig.h"
struct RoleSkinFields {
    uint8_t                   ClothType                     ; // 0x18
    uint8_t                   ColorID                       ; // 0x19
    uint8_t                   GoGetPos                      ; // 0x1A
    uint8_t                   HatSubMode                    ; // 0x1B
    bool                      HideInBag                     ; // 0x1C
    uint8_t                   IsCanBeUsedForAllRole         ; // 0x1D
    bool                      IsCloseScreenSaver            ; // 0x1E
    uint8_t                   IsDisassemble                 ; // 0x1F
    uint8_t                   SecondTab                     ; // 0x20
    bool                      ShowInBag                     ; // 0x21
    bool                      ShowRare                      ; // 0x22
    int                       BRBagAssetID                  ; // 0x24
    int                       BRClothAssetID                ; // 0x28
    int                       BRHatAssetID                  ; // 0x2C
    int                       BRLeftArmAssetID              ; // 0x30
    int                       BRSuitAssetID                 ; // 0x34
    int                       BRWingAssetID                 ; // 0x38
    int                       BagAssetID                    ; // 0x3C
    int                       CamoID                        ; // 0x40
    int                       ClothAssetID                  ; // 0x44
    int                       FxAssetIDHandGestureUI        ; // 0x48
    int                       FxAssetIDShow                 ; // 0x4C
    int                       FxAssetID_1P                  ; // 0x50
    int                       FxAssetID_3P                  ; // 0x54
    int                       FxAssetID_UI                  ; // 0x58
    int                       HatAssetID                    ; // 0x5C
    uint32_t                  ID                            ; // 0x60
    int                       LeftArm1PAssetID              ; // 0x64
    int                       LeftArmAssetID                ; // 0x68
    int                       ShowBagAssetID                ; // 0x6C
    int                       ShowClothAssetID              ; // 0x70
    int                       ShowHatAssetID                ; // 0x74
    int                       SubTypeForCommonAttr          ; // 0x78
    int                       SuitAssetID                   ; // 0x7C
    int                       WingAssetID                   ; // 0x80
    Array<int> *              ExtraAttriAssetIDs_1P         ; // 0x88
    Array<int> *              ExtraAttriAssetIDs_3P         ; // 0x90
    Array<int> *              ExtraAttriAssetIDs_UI         ; // 0x98
    void*                     GoGetUrl                      ; // 0xA0
    void*                     LOCID_Describe                ; // 0xA8
    void*                     LOCID_HowToGet                ; // 0xB0
    void*                     LOCID_Name                    ; // 0xB8
    Array<int> *              MaterialIDs                   ; // 0xC0
};
RoleSkinFields* roleskinFields;

struct CharacterModelFields {
    uint8_t                   BindEffect1PType              ; // 0x10
    bool                      Female                        ; // 0x11
    uint32_t                  AvatarAnimationType           ; // 0x14
    int                       BRBagModel                    ; // 0x18
    int                       BRHeadModel                   ; // 0x1C
    int                       BRLobby                       ; // 0x20
    int                       BRModel                       ; // 0x24
    int                       BindEffect1P                  ; // 0x28
    int                       ChangeClipEffect1P            ; // 0x2C
    int                       DefaultModelID                ; // 0x30
    int                       Guarder1P                     ; // 0x34
    int                       Guarder3P                     ; // 0x38
    int                       GuarderBagModel               ; // 0x3C
    int                       GuarderHeadModel              ; // 0x40
    int                       GuarderLobby                  ; // 0x44
    int                       HeadIgnoreGUPSkin             ; // 0x48
    int                       SpReceiveAnimType             ; // 0x4C
    int                       Traitor1P                     ; // 0x50
    int                       Traitor3P                     ; // 0x54
    Array<float> *            BagOffset                     ; // 0x58
    void*                     Desc                          ; // 0x60
    Array<float> *            VehicleOffset                 ; // 0x68
    Array<int> *              VestOtherModelID              ; // 0x70
    uintptr_t                 ItemID                        ; // 0x78
    uintptr_t                 LitePackDefault               ; // 0x80
};
CharacterModelFields* characterfields;



struct RolePackFields {
    int                       mMatchRoomEasterEggType       ; // 0x10
    uint32_t                  mMatchRoomEasterEggCharacterID; // 0x14
    void*                     mMatchRoomEasterEggActionName ; // 0x18
    bool                      DisableCustomize              ; // 0x20
    bool                      EntryDefaultAppearance        ; // 0x21
    bool                      SkipWinnerCircleAnimation     ; // 0x22
    bool                      UseDynamicLobbyScene          ; // 0x23
    bool                      UseVFWFeature                 ; // 0x24
    int                       AirItem1                      ; // 0x28
    int                       AnimationWhenSell             ; // 0x2C
    int                       CabinIndivID                  ; // 0x30
    int                       DeadBoxID                     ; // 0x34
    int                       DynamicRoomAssetID            ; // 0x38
    int                       DynamicRoomUnlockItemID       ; // 0x3C
    int                       EntryAnimID                   ; // 0x40
    int                       EntryUIEffectAssetID          ; // 0x44
    int                       EntryVideoAnimID              ; // 0x48
    float                     EntryVideoPlayTime            ; // 0x4C
    int                       EntryVideoTagAnimID           ; // 0x50
    int                       FPIndividuationUseUIAsset     ; // 0x54 NEW (GarenaNew)
    int                       GestureId                     ; // 0x58
    int                       HandEffectUI                  ; // 0x5C
    int                       HomeEasterEggAssetID          ; // 0x60
    float                     HomeEasterEggCoolingTime      ; // 0x64
    int                       HomeEasterEggType            ; // 0x68
    int                       KillStreakSkinID              ; // 0x6C
    int                       LoadingFrame                  ; // 0x70
    int                       LobbySceneType                ; // 0x74
    int                       MVPIndivID                    ; // 0x78
    int                       MatchRoomSort                 ; // 0x7C
    int                       OpenSceneIndivID              ; // 0x80
    int                       PendantShowID                 ; // 0x84
    int                       PetID                         ; // 0x88
    int                       PetSwitchEffectAssetID        ; // 0x8C
    int                       RoleFeatureType               ; // 0x90
    uint32_t                  RolePackID                    ; // 0x94
    int                       SkillSkinID                   ; // 0x98
    int                       SkillSkinUI                   ; // 0x9C
    int                       SpecialSceneFrameGroupAssetID ; // 0xA0
    uint32_t                  TODSceneID                    ; // 0xA4
    int                       VTOLShowAssetID               ; // 0xA8
    void*                     AirPoseBR                     ; // 0xB0
    void*                     EntryAnim                     ; // 0xB8
    void*                     EntryIdleAnim                 ; // 0xC0
    Array<int> *              EntryIdleItems                ; // 0xC8
    Array<int> *              EntryItems                    ; // 0xD0
    Array<void*> *            EntryItemsAnim                ; // 0xD8
    Array<void*> *            EntryItemsIdleAnim            ; // 0xE0
    void*                     EntryUIAnimationStateName     ; // 0xE8
    void*                     EntryVideo                    ; // 0xF0
    void*                     HandEffectUISprite            ; // 0xF8
    Array<void*> *            IdleActionName                ; // 0x100
    Array<int> *              IdleRandomWidget              ; // 0x108
    Array<void*> *            InteractIdleActionName        ; // 0x110
    Array<int> *              InteractIdleRandomWidget      ; // 0x118
    void*                     LOCID_AirPoseDesc             ; // 0x120
    void*                     LOCID_FeatureArchiveDesc      ; // 0x128
    void*                     LOCID_FeatureArchiveName      ; // 0x130
    void*                     LOCID_HandEffectDesc          ; // 0x138
    void*                     LOCID_HandEffectName          ; // 0x140
    void*                     LOCID_SkillSkinDesc           ; // 0x148
    Array<int> *              LobbyAirItems                 ; // 0x150
    Array<void*> *            LobbyAirItemsAnim             ; // 0x158
    void*                     MatchRoomEasterEggs           ; // 0x160
    Array<int> *              MatchRoomItems                ; // 0x168
    Array<void*> *            MatchRoomItemsAnim            ; // 0x170
    void*                     MatchRoomPose                 ; // 0x178
    void*                     MatchRoomSpecialEnter         ; // 0x180
    void*                     MatchRoomSpecialLeave         ; // 0x188
    void*                     PicAfterVideo                 ; // 0x190
    Array<int> *              ShowAssets                    ; // 0x198
    Array<void*> *            ShowBnkModule                 ; // 0x1A0 NEW (GarenaNew: HalfString[])
    Array<void*> *            ShowBnkName                   ; // 0x1A8 NEW (GarenaNew: string[])
    void*                     SpecialScene                  ; // 0x1B0
    void*                     UISpecialSpriteName           ; // 0x1B8
    void*                     VideoWhenReceive              ; // 0x1C0
};
RolePackFields* packfields;


struct RoleConfFields {
    uint32_t                  BaseCharacterID               ; // 0x10
    uint32_t                  roleLeftArmID                 ; // 0x14
    uint32_t                  roleFinalSuitID               ; // 0x18
    uint32_t                  roleBasicHologramID           ; // 0x1C
    uint8_t                   ArchiveSwitch                 ; // 0x20
    uint8_t                   ArmorType                     ; // 0x21
    uint8_t                   ColorID                       ; // 0x22
    uint8_t                   ColorSubID                    ; // 0x23
    uint8_t                   DefaultPerk_1                 ; // 0x24
    uint8_t                   DefaultPerk_2                 ; // 0x25
    uint8_t                   DefaultPerk_3                 ; // 0x26
    bool                      DefaultShow                   ; // 0x27
    uint8_t                   DefaultSkill_1                ; // 0x28
    bool                      ExternalUnVisible             ; // 0x29
    bool                      IsVFW                         ; // 0x2A
    uint8_t                   Loadout_Magnifier_Flag        ; // 0x2B
    uint8_t                   RoleLvGroupID                 ; // 0x2C
    bool                      ShowInBag                     ; // 0x2D
    uint8_t                   ShowOrder                     ; // 0x2E
    bool                      ShowRare                      ; // 0x2F
    int                       BlockAppearance               ; // 0x30
    uint32_t                  ID                            ; // 0x34
    int                       JetPackInfoID                 ; // 0x38
    int                       KeepInCatalog                 ; // 0x3C
    float                     RTPCMaxValue                  ; // 0x40
    int                       RolePackID                    ; // 0x44
    void*                     AudioSwitch                   ; // 0x48
    void*                     BRBankNameEX                  ; // 0x50
    void*                     BasicAudioBank                ; // 0x58
    void*                     BasicAudioBank2               ; // 0x60
    void*                     BasicAudioBank3               ; // 0x68
    void*                     DefaultAudioBank              ; // 0x70
    void*                     DefaultAudioBank2             ; // 0x78
    void*                     DefaultAudioEventEx           ; // 0x80
    void*                     FoleyAudioBank                ; // 0x88
    void*                     FoleyAudioNameEx              ; // 0x90
    void*                     LOCID_Desc                    ; // 0x98
    void*                     LOCID_Name                    ; // 0xA0
    void*                     LitePackageKeyName            ; // 0xA8
    void*                     MPBankNameEx                  ; // 0xB0
    void*                     PVEBankNameEX                 ; // 0xB8
    void*                     RTPCName                      ; // 0xC0
    Array<int> *              RoleSkinBox                   ; // 0xC8
    void*                     SpecialAudioBank              ; // 0xD0
    void*                     SpecialAudioBank2             ; // 0xD8
    void*                     SpecialAudioEventEx           ; // 0xE0
    void*                     SpecialTips                   ; // 0xE8
    Array<int> *              SupportVoiceTypes             ; // 0xF0
    uintptr_t                 WinnerCircle                  ; // 0xF8
};
RoleConfFields* roleFields;


struct ItemResourceFields {
    unsigned short            UIMiniSpriteNameIndex    ; // 0x10 (renamed GarenaNew; was UIMiniSpriteName)
    unsigned short            UISmallSpriteNameIndex   ; // 0x12 (renamed GarenaNew)
    unsigned short            UISpriteNameIndex        ; // 0x14 (renamed GarenaNew)
    unsigned short            UISquareSpriteNameIndex  ; // 0x16 (renamed GarenaNew)
    int                       FxAssetID                     ; // 0x18
    int                       ID                            ; // 0x1C
    int                       InventoryModelID              ; // 0x20
    int                       ModelAssetIDRaw               ; // 0x24
    uintptr_t                 AvatarModelID                 ; // 0x28
};
ItemResourceFields* itemFields;


struct WeaponConfFields {
    uint8_t                   Accuracy                      ; // 0x20
    bool                      CanEquipOptic                 ; // 0x21
    uint8_t                   ColorID                       ; // 0x22
    uint8_t                   ColorSubID                    ; // 0x23
    uint8_t                   Control                       ; // 0x24
    uint8_t                   Damage                        ; // 0x25
    bool                      ExternalUnVisible             ; // 0x26
    uint8_t                   FireRate                      ; // 0x27
    uint8_t                   LOCID_HowToGet                ; // 0x28
    uint8_t                   MaxAttach                     ; // 0x29
    uint8_t                   MaxSkill                      ; // 0x2A
    uint8_t                   Mobility                      ; // 0x2B
    uint8_t                   Range                         ; // 0x2C
    bool                      ShowRare                      ; // 0x2D
    uint8_t                   SuperShowGroup                ; // 0x2E
    uint8_t                   WeaponBluePrintType           ; // 0x2F
    uint8_t                   WinnerCircleAnimID            ; // 0x30
    uint32_t                  BaseWeaponId                  ; // 0x34
    int                       DefWeaponSkinID               ; // 0x38
    int                       DefaultKillBrocast            ; // 0x3C
    uint32_t                  ID                            ; // 0x40
    int                       IsDouble                      ; // 0x44
    int                       WinnerCircleWeaponMountType   ; // 0x48
    void*                     ChangeColorStr                ; // 0x50
    Array<uint8_t> *          EnableCamoBeta                ; // 0x58
    void*                     LOCID_Desc                    ; // 0x60
    void*                     LOCID_Name                    ; // 0x68
    Array<float> *            ModelRotation                 ; // 0x70
    Array<int> *              UIProperty                    ; // 0x78
    Array<uint8_t> *          UIPropertyUnlockLevel         ; // 0x80

};
WeaponConfFields* weaponconfFields;




struct Item2InventoryFields {
    int                       m_EWeaponName                 ; // 0x10
    bool                      IsBaseType                    ; // 0x14
    int                       AnimationTemplateItemID       ; // 0x18
    int                       FallbackWeaponID              ; // 0x1C
    int                       ItemID                        ; // 0x20
    int                       WeaponAssetGroupID            ; // 0x24
    int                       WeaponIconID                  ; // 0x28
};
Item2InventoryFields* item2Fields;


struct WeaponAssetGroupFields {
     int FireEffectGroupID; //0x40 
     int Id; //0x44 
     int MeshAssetID1P; // 0x48
	 int MeshAssetID3P; // 0x4C
     int MeshAssetID3P_L; // 0x50
	 int MeshAssetIDUI; // 0x54
};
WeaponAssetGroupFields* weaponAssetFields;


struct WeaponFireEffectFields {
bool                      ShellDropCanOverrideByMagazine; // 0x10
    int                       AssetIdFor1P                  ; // 0x14
    int                       AssetIdFor3P                  ; // 0x18
    int                       AssetIdForBulletSmoke1P       ; // 0x1C
    int                       AssetIdForBulletSmoke3P       ; // 0x20
    int                       AssetIdForBulletTrack1P       ; // 0x24
    int                       AssetIdForBulletTrack3P       ; // 0x28
    int                       AssetIdForCharging1P          ; // 0x2C
    int                       AssetIdForCrossHair           ; // 0x30
    int                       AssetIdForDecalEffect         ; // 0x34
    int                       AssetIdForExtra1P             ; // 0x38
    int                       AssetIdForExtraBulletSmoke1P  ; // 0x3C
    int                       AssetIdForExtraBulletSmoke3P  ; // 0x40
    int                       AssetIdForHip1P               ; // 0x44
    int                       AssetIdForHip3P               ; // 0x48
    int                       AssetIdForHitEnemy            ; // 0x4C
    int                       AssetIdForInspectionScreenEffect; // 0x50
    int                       AssetIdForSecondBulletSmoke1P ; // 0x54
    int                       AssetIdForSecondBulletSmoke3P ; // 0x58
    int                       AssetIdForSecondHip1P         ; // 0x5C
    int                       AssetIdForSecondHip3P         ; // 0x60
    int                       AttachAssetIdFor1P            ; // 0x64
    int                       AttachAssetIdFor3P            ; // 0x68
    int                       AttachAssetIdForHip1P         ; // 0x6C
    int                       AttachAssetIdForHip3P         ; // 0x70
    int                       DefaultKillEffectLevelUI      ; // 0x74
    float                     HitEffectDelayDestroyTime     ; // 0x78
    int                       HitEffectType                 ; // 0x7C
    int                       Id                            ; // 0x80
    float                     LevelEffectDelayTimeUI        ; // 0x84
    float                     LevelEffectDelayTimeUI_King   ; // 0x88
    Array<int> *              AssetIdForInspectionEffect    ; // 0x90
    Array<int> *              AssetIdForLevelEffects        ; // 0x98
    Array<int> *              AssetIdForLevelEffectsUI      ; // 0xA0
    Array<int> *              AssetIdsForCircleBluntDecal   ; // 0xA8
    Array<int> *              AssetIdsForCrustDecal         ; // 0xB0
    Array<int> *              AssetIdsForExtraEffects       ; // 0xB8
    Array<int> *              AssetIdsForExtraEffects3P     ; // 0xC0
    Array<int> *              AssetIdsForExtraEffectsUI     ; // 0xC8
    Array<int> *              AssetIdsForMeleeAttack        ; // 0xD0
    Array<int> *              AssetIdsForMetalDecal         ; // 0xD8
    Array<int> *              AssetIdsForShellDrop1P        ; // 0xE0
    Array<int> *              AssetIdsForShellDrop3P        ; // 0xE8
    Array<int> *              AssetIdsForStripBluntDecal    ; // 0xF0
    Array<int> *              BRKillCountTimePlus           ; // 0xF8
    Array<int> *              BRKillCountTimePlus_King      ; // 0x100
    void*                     FireSoundExtend               ; // 0x108
    Array<int> *              HitEffectAssetIds             ; // 0x110
    Array<int> *              KillCountForLevelEffect       ; // 0x118
    Array<int> *              KillCountForLevelEffect_King  ; // 0x120
    Array<int> *              MPKillCountTimePlus           ; // 0x128
    Array<int> *              MPKillCountTimePlus_King      ; // 0x130
    Array<bool> *             MeleeEffectDetachParent       ; // 0x138
    Array<void*> *            SocketForInspectionEffect     ; // 0x140
    Array<void*> *            SocketForLevelEffects         ; // 0x148
    Array<void*> *            SocketForLevelEffectsUI       ; // 0x150
    void*                     SocketNameForExtra1P          ; // 0x158
    Array<void*> *            SocketsForExtraEffects        ; // 0x160
    Array<void*> *            SocketsForExtraEffects3P      ; // 0x168
    Array<void*> *            SocketsForExtraEffectsUI      ; // 0x170
    Array<void*> *            SocketsForMeleeAttack         ; // 0x178
    Array<void*> *            SocketsForShellDrop1P         ; // 0x180
    Array<void*> *            SocketsForShellDrop3P         ; // 0x188
};
WeaponFireEffectFields* weaponfireFields;



struct WeaponConfExtraFields {
    uint8_t                   DefaultMythicArmor            ; // 0x10
    uint8_t                   DefaultMythicSig              ; // 0x11
    uint8_t                   GoGetPos                      ; // 0x12
    uint8_t                   SecondTab                     ; // 0x13
    uint8_t                   ThirdTab                      ; // 0x14
    int                       DefaultDeadReplayEffectId     ; // 0x18
    int                       DefaultKillEffectId           ; // 0x1C
    int                       FireEffectGroupID             ; // 0x20
    uint32_t                  ID                            ; // 0x24
    void*                     GoGetUrl                      ; // 0x28
    void*                     IdleAnimationIndex            ; // 0x30
    Array<uint8_t> *          OpenViewSkill                 ; // 0x38
    Array<uint8_t> *          OpenViewSkillUnlockLevel      ; // 0x40
    Array<uint8_t> *          PropertyModifys               ; // 0x48
};
WeaponConfExtraFields* weaponextraFields;




struct MythicArmorFields {
    bool                      IsAutoDemolition              ; // 0x10 NEW (GarenaNew)
    bool                      ShowInBag                     ; // 0x11 NEW (GarenaNew)
    int                       AssetID                       ; // 0x14
    int                       ColorID                       ; // 0x18
    int                       ColorSubID                    ; // 0x1C
    int                       GoGetPos                      ; // 0x20
    int                       ID                            ; // 0x24
    int                       MythicArmorLevel              ; // 0x28
    int                       SecondTab                     ; // 0x2C
    int                       ThirdTab                      ; // 0x30
    Array<void*> *            EquippedWeaponIcon            ; // 0x38 NEW (GarenaNew: string[])
    void*                     GoGetUrl                      ; // 0x40 NEW (GarenaNew)
    void*                     LOCID_Desc                    ; // 0x48 NEW (GarenaNew)
    void*                     LOCID_HowToGet                ; // 0x50 NEW (GarenaNew)
    void*                     LOCID_Name                    ; // 0x58 NEW (GarenaNew)
    Array<int> *              WeaponCanEquip                ; // 0x60 NEW (GarenaNew)
};
MythicArmorFields* mythicarmorFields;

struct MythicArmor {
    int level1 = 0;
    int level2 = 0;
    
    int count = 0; 
                                
    void addArmor(int id) {
        // Safety check added so the count never goes past level 3
        if (count == 0)      level1 = id;
        else if (count == 1) level2 = id;
        
        if (count < 2) count++; // Proteksyon sa paulit-ulit na salo ng data
    }
};
std::unordered_map<int, MythicArmor> gunArmorMap;
static int selectedArmorLevel = 0; // default level 3



struct MythicSightFields {
     bool ShowInBag; //0x10 
     char pad_11[3];
     int AssetID; //0x14 
     int ColorID; //0x18 
     int ColorSubID; //0x1C 
     uint ID; //0x20 
     int RelateMythicSight; //0x24 
     void* LOCID_Desc; //0x28 
     void* LOCID_Name; //0x30 
     Array<int> **WeaponCanEquip; //0x38
};
MythicSightFields* mythicsightFields;


struct MythicSights {
    int level1 = 0;
    int level2 = 0;
    int level3 = 0;
    int count = 0; 
                                
    void addSight(int id) {
        // Safety check added so the count never goes past level 3
        if (count == 0)      level1 = id;
        else if (count == 1) level2 = id;
        else if (count == 2) level3 = id;
        
        if (count < 3) count++; // Proteksyon sa paulit-ulit na salo ng data
    }
};
std::unordered_map<int, MythicSights> gunSightsMap;
static int selectedSightLevel = 0; // default level 3

// Skin CUSTOMIZE popup (screenshot style): tap sa list -> popup, Execute para mag-apply.
static bool showConfigPopup = false;
static std::string pendingSkinName = "";
static std::string selectedCharName = "";





struct KillEffectItemFields {
    Array<int> **             RealAssetIDs; // 0x10
    bool                      IsAutoDemolition; // 0x18
    bool                      ShowInBag; // 0x19
    int                       ColorID; // 0x1C
    int                       ColorSubID; // 0x20
    int                       CurrencyID; // 0x24
    int                       GoGetPos; // 0x28
    int                       ID; // 0x2C
    int                       SecondTab; // 0x30
    int                       SellPrice; // 0x34
    int                       SellProtection; // 0x38
    int                       ThirdTab; // 0x3C
    Array<int> **             AssetID; // 0x40
    Array<int> **             AssetID_CN; // 0x48
    Array<int> **             AssetID_GA; // 0x50
    Array<int> **             AssetID_KR; // 0x58
    Array<int> **             AssetID_VNG; // 0x60
    void*                     GoGetUrl; // 0x68
    Array<int> **             KillCount; // 0x70
    void*                     LOCID_Desc; // 0x78
    void*                     LOCID_HowToGet; // 0x80
    void*                     LOCID_Name; // 0x88
    Array<int> **             WeaponCanEquip; // 0x90
};
KillEffectItemFields* killeffectFields;



struct BRDeadboxSkinFields {
    int                       ColorID; // 0x10
    int                       DeadBoxEffectAsset; // 0x14
    int                       Flag; // 0x18
    int                       FlagAsset; // 0x1C
    uint32_t                  ID; // 0x20
    int                       ModelAsset3P; // 0x24
    int                       ModelAssetUI; // 0x28
    int                       PickUpSelf; // 0x2C NEW (GarenaNew)
    void*                     LOCID_Desc; // 0x30 NEW (GarenaNew)
    void*                     LOCID_Name; // 0x38 NEW (GarenaNew)
    Vector3                   FlagBound; // 0x40 NEW (GarenaNew)
    Vector3                   LocalPosition; // 0x4C NEW (GarenaNew)
};
BRDeadboxSkinFields* deadboxFields;
std::unordered_map<int, BRDeadboxSkinFields*> BRDeadBox;


struct BRDropPlaneSkinFields {
    int                       ColorID; // 0x10
    uint32_t                  ID; // 0x14
    int                       ModelAsset1P; // 0x18
    int                       ModelAsset3P; // 0x1C
    int                       ModelAssetCutScene; // 0x20
    int                       ModelAssetUI; // 0x24
    int                       Priority; // 0x28
    void*                     LOCID_Desc; // 0x30 NEW (GarenaNew)
    void*                     LOCID_Name; // 0x38 NEW (GarenaNew)
    Array<int> *              ModelReplaceMatAssetList; // 0x40 NEW (GarenaNew)
    Array<void*> *            ModelReplaceMatNameList; // 0x48 NEW (GarenaNew: string[])
};
BRDropPlaneSkinFields* dropplaneFields;
std::unordered_map<int, std::vector<BRDropPlaneSkinFields*>> BRDropPlane;


struct GunFlameItemConfig {
    int                       HowToGetPos; // 0x10 NEW (GarenaNew: <HowToGetPos>k__BackingField)
    bool                      IsAutoDemolition; // 0x14 NEW (GarenaNew)
    bool                      ShowInBag; // 0x15 NEW (GarenaNew)
    int                       AssetID; // 0x18
    int                       ColorID; // 0x1C
    int                       ColorSubID; // 0x20
    uint32_t                  CurrencyID; // 0x24
    int                       GoGetPos; // 0x28
    uint32_t                  ID; // 0x2C
    int                       SecondTab; // 0x30
    int                       SellPrice; // 0x34 NEW (GarenaNew)
    int                       SellProtection; // 0x38 NEW (GarenaNew)
    int                       ThirdTab; // 0x3C NEW (GarenaNew)
    Array<int> *              FrontEndFireMode; // 0x40 NEW (GarenaNew)
    void*                     GoGetUrl; // 0x48 NEW (GarenaNew)
    void*                     LOCID_Desc; // 0x50 NEW (GarenaNew)
    void*                     LOCID_HowToGet; // 0x58 NEW (GarenaNew)
    void*                     LOCID_Name; // 0x60 NEW (GarenaNew)
    Array<int> *              WeaponCanEquip; // 0x68 NEW (GarenaNew)
};
GunFlameItemConfig* gunflameFields;

struct VehicleSkinConfFields {
    uint8_t                   ColorID                       ; // 0x10
    bool                      DisableInCollection           ; // 0x11 NEW (GarenaNew)
    bool                      ExternalUnVisible             ; // 0x12 (was 0x11)
    uint8_t                   GoGetPos                      ; // 0x13 (was 0x12)
    bool                      IsAutoDemolition              ; // 0x14 (was 0x13)
    uint8_t                   LockedShowOrder               ; // 0x15 (was 0x14)
    bool                      ShowInBag                     ; // 0x16 (was 0x15)
    bool                      ShowRare                      ; // 0x17 (was 0x16)
    uint8_t                   SkinMusicsID                  ; // 0x18 (was 0x17)
    uint8_t                   SkinStyle                     ; // 0x19 (was 0x18)
    int                       CurrencyID                    ; // 0x1C
    int                       ID                            ; // 0x20
    int                       MusicsID                      ; // 0x24
    int                       NewVehicleResId               ; // 0x28
    float                     RoomShowScale                 ; // 0x2C
    int                       SellPrice                     ; // 0x30
    int                       SkinExtraMesh                 ; // 0x34
    int                       SkinParam                     ; // 0x38
    int                       SkinParam2                    ; // 0x3C
    int                       SkinParam3                    ; // 0x40
    int                       UILowModel                    ; // 0x44
    int                       VehicleId                     ; // 0x48
    void*                     AudioDownloadKey              ; // 0x50
    Array<int> *              BrLobbyFx                     ; // 0x58 NEW (GarenaNew: int[])
    Array<void*> *            BrLobbySocket                 ; // 0x60 NEW (GarenaNew: string[])
    void*                     FeatureDescLocid1             ; // 0x68 (was 0x58)
    void*                     FeatureDescLocid2             ; // 0x70 (was 0x60)
    Array<uint8_t> **         GameType                      ; // 0x78 (was 0x68)
    void*                     GoGetUrl                      ; // 0x80 (was 0x70)
    void*                     LOCID_Desc                    ; // 0x88 (was 0x78)
    void*                     LOCID_HowToGet                ; // 0x90 (was 0x80)
    void*                     LOCID_Name                    ; // 0x98 (was 0x88)
    void*                     PreloadRes                    ; // 0xA0 (was 0x90)
    void*                     ReceiveSceneBGName            ; // 0xA8 (was 0x98)
    void*                     RoomShowAction                ; // 0xB0 (was 0xA0)
    Array<float> **           RoomShowPos                   ; // 0xB8 (was 0xA8)
    Array<float> **           RoomShowRot                   ; // 0xC0 (was 0xB0)
    Array<int> **             ShowFx                        ; // 0xC8 (was 0xB8)
    Array<void*> **           ShowSocket                    ; // 0xD0 (was 0xC0)
    Array<int> **             SkinParams                    ; // 0xD8 (was 0xC8)
    void*                     WeaponSkin                    ; // 0xE0 (was 0xD0)
    Array<int> **             WheelFx                       ; // 0xE8 (was 0xD8)
    Array<void*> **           WheelSocket                   ; // 0xF0 (was 0xE0)
    uintptr_t                 HornSound                     ; // 0xF8 (was 0xE8)
    uintptr_t                 HornSound_hall                ; // 0x100 (was 0xF0)
    uintptr_t                 HornStopSound                 ; // 0x108 (was 0xF8)
    uintptr_t                 HornStopSound_hall            ; // 0x110 (was 0x100)
};
VehicleSkinConfFields* vehicleSkinConfFields;




struct WeaponPartAsset {
    int                       EWeaponName; // 0x10
    int                       EOverrideCategory; // 0x14
    uint8_t                   AnimatorControllerType; // 0x18
    uint8_t                   AnimatorControllerType3P; // 0x19
    uint8_t                   BoltAnimType; // 0x1A
    uint8_t                   ChangeClipAnimType; // 0x1B
    uint8_t                   ColourID; // 0x1C
    uint8_t                   ExtraAssetCategory; // 0x1D
    bool                      ForceVisible; // 0x1E NEW (GarenaNew)
    bool                      HasEmptyGunView; // 0x1F (was 0x1E)
    bool                      HasQuickChangeClip; // 0x20 (was 0x1F)
    bool                      HideWeaponForSight; // 0x21 (was 0x20)
    uint8_t                   SecondExtraAssetCategory; // 0x22 (was 0x21)
    bool                      UseWeaponCamo; // 0x23 (was 0x22)
    int                       BulletExplodeEffectAssetID; // 0x24
    int                       ExtraAssetID1P; // 0x28
    int                       ExtraAssetID3P; // 0x2C
    int                       ExtraAssetIDUI; // 0x30
    int                       FemaleMeshAssetID3P; // 0x34
    int                       MeshAssetID1P; // 0x38
    int                       MeshAssetID3P; // 0x3C
    int                       MeshAssetIDUI; // 0x40
    float                     ModelScale; // 0x44
    int                       MuzzleFlashAssetID1P; // 0x48
    int                       MuzzleFlashAssetID3P; // 0x4C
    int                       MuzzleFlashToHipAssetID1P; // 0x50
    int                       MuzzleFlashToHipAssetID3P; // 0x54
    int                       PartItemID; // 0x58
    int                       PupilMeshAssetID1P; // 0x5C
    int                       SecondExtraAssetID1P; // 0x60
    int                       SecondExtraAssetID3P; // 0x64
    int                       SecondExtraAssetIDUI; // 0x68
    float                     SpriteScale; // 0x6C
    int                       SraLineEffectAssetID; // 0x70
    float                     SraLineEffectScale; // 0x74
    int                       SraPointEffectAssetID; // 0x78
    int                       WeaponItemID; // 0x7C
    void*                     AttachSocket; // 0x80
    void*                     ExtraAttachSocket; // 0x88
    void*                     LOCID_Desc; // 0x90
    void*                     LOCID_Name; // 0x98
    Array<float> **           LeftLaserRotation; // 0xA0
    Array<uint8_t> **         OtherExtraAssetCategorys; // 0xA8
    Array<int> **             OtherExtraAssetID1Ps; // 0xB0
    Array<int> **             OtherExtraAssetID3Ps; // 0xB8
    Array<int> **             OtherExtraAssetIDUIs; // 0xC0
    Array<void*> **           OtherExtraAttachSockets; // 0xC8
    void*                     OverrideCategory; // 0xD0
    Array<float> **           RightLaserRotation; // 0xD8
    void*                     SecondExtraAttachSocket; // 0xE0
    void*                     SpriteNameH; // 0xE8
    void*                     WeaponName; // 0xF0
};
WeaponPartAsset* weaponpartAsset;




struct BRWeaponFields {
    Array<int> *              Propertys                     ; // 0x10
    Array<bool> *             AttachSlotUsability           ; // 0x18
    int                       WeaponName                    ; // 0x20
    int                       EWeaponCategory               ; // 0x24
    bool                      Barrel                        ; // 0x28
    bool                      Body                          ; // 0x29
    bool                      CanStack                      ; // 0x2A
    uint8_t                   Init_barrel                   ; // 0x2B
    uint8_t                   Init_body                     ; // 0x2C
    uint8_t                   Init_magazine                 ; // 0x2D
    uint8_t                   Init_perk_1                   ; // 0x2E
    uint8_t                   Init_perk_2                   ; // 0x2F
    uint8_t                   Init_perk_3                   ; // 0x30
    uint8_t                   Init_stock                    ; // 0x31
    uint8_t                   Init_underbarrel              ; // 0x32
    bool                      IsBluePrint                   ; // 0x33
    bool                      IsOpticView                   ; // 0x34
    bool                      IsPickTipHide                 ; // 0x35
    bool                      IsShow                        ; // 0x36
    bool                      Magazine                      ; // 0x37
    bool                      Optic                         ; // 0x38
    bool                      Perk_1                        ; // 0x39
    bool                      Perk_2                        ; // 0x3A
    bool                      Perk_3                        ; // 0x3B
    bool                      ShowLightEffect               ; // 0x3C NEW (GarenaNew)
    uint8_t                   StackNum                      ; // 0x3D (was 0x3C)
    bool                      Stock                         ; // 0x3E (was 0x3D)
    uint8_t                   SubItemType                   ; // 0x3F (was 0x3E)
    bool                      Underbarrel                   ; // 0x40 (was 0x3F)
    uint8_t                   WeaponCategory                ; // 0x41 (was 0x40)
    int                       ClipItemId                    ; // 0x44
    int                       Init_optic                    ; // 0x48
    int                       ItemID                        ; // 0x4C
    int                       Quality                       ; // 0x50
    int                       SortParam                     ; // 0x54
    Array<uint8_t> *          GameType                      ; // 0x58
    void*                     LOCID_Brief                   ; // 0x60
};
BRWeaponFields* bRWeaponFields;
std::vector<BRWeaponFields*> brWeaponsAll;


struct BREquipmentSkinFields {
    uint8_t                   ColorID                       ; // 0x10
    uint8_t                   DefaultSkin                   ; // 0x11
    uint8_t                   EquipmentType                 ; // 0x12
    bool                      ExternalUnVisible             ; // 0x13
    uint8_t                   GoGetPos                      ; // 0x14
    bool                      IsJetpackWingsuit             ; // 0x15
    bool                      ShowInBag                     ; // 0x16
    bool                      ShowRare                      ; // 0x17
    uint8_t                   SkinType                      ; // 0x18
    int                       AssetID3P                     ; // 0x1C
    uint32_t                  BelongtoID                    ; // 0x20
    int                       CamoID                        ; // 0x24
    uint32_t                  ID                            ; // 0x28
    int                       TailAssetID                   ; // 0x2C
    int                       UIModelID                     ; // 0x30
    void*                     LOCID_Describe                ; // 0x38
    void*                     LOCID_HowToGet                ; // 0x40
    void*                     LOCID_Name                    ; // 0x48
    Array<int> *              SkinIDMainWRoot               ; // 0x50
};
BREquipmentSkinFields* bREquipmentSkinFields;
std::unordered_map<uint8_t, std::vector<BREquipmentSkinFields*>> brequipmentEdit;


//========================={ copy all }========================

std::vector<WeaponPartAsset*> weaponsParts;

// CRASHFIX: scalar-only copy. The old memcpy() also copied string/Array*
// pointers from the donor config; after a scene change those dangle and the
// game crashes ingame when it dereferences them. Own pointers/sockets/names stay.
void CopyWeaponPartAssetExcept(WeaponPartAsset* dst, WeaponPartAsset* src) {
    if (!dst || !src || !Tools::IsPtrValid((void*)dst) || !Tools::IsPtrValid((void*)src)) return;
    dst->EOverrideCategory = src->EOverrideCategory;
    dst->AnimatorControllerType = src->AnimatorControllerType;
    dst->AnimatorControllerType3P = src->AnimatorControllerType3P;
    dst->BoltAnimType = src->BoltAnimType;
    dst->ChangeClipAnimType = src->ChangeClipAnimType;
    dst->ColourID = src->ColourID;
    dst->ExtraAssetCategory = src->ExtraAssetCategory;
    dst->ForceVisible = src->ForceVisible;
    dst->HasEmptyGunView = src->HasEmptyGunView;
    dst->HasQuickChangeClip = src->HasQuickChangeClip;
    dst->HideWeaponForSight = src->HideWeaponForSight;
    dst->SecondExtraAssetCategory = src->SecondExtraAssetCategory;
    dst->UseWeaponCamo = src->UseWeaponCamo;
    dst->BulletExplodeEffectAssetID = src->BulletExplodeEffectAssetID;
    dst->ExtraAssetID1P = src->ExtraAssetID1P;
    dst->ExtraAssetID3P = src->ExtraAssetID3P;
    dst->ExtraAssetIDUI = src->ExtraAssetIDUI;
    dst->FemaleMeshAssetID3P = src->FemaleMeshAssetID3P;
    dst->MeshAssetID1P = src->MeshAssetID1P;
    dst->MeshAssetID3P = src->MeshAssetID3P;
    dst->MeshAssetIDUI = src->MeshAssetIDUI;
    dst->ModelScale = src->ModelScale;
    dst->MuzzleFlashAssetID1P = src->MuzzleFlashAssetID1P;
    dst->MuzzleFlashAssetID3P = src->MuzzleFlashAssetID3P;
    dst->MuzzleFlashToHipAssetID1P = src->MuzzleFlashToHipAssetID1P;
    dst->MuzzleFlashToHipAssetID3P = src->MuzzleFlashToHipAssetID3P;
    dst->PupilMeshAssetID1P = src->PupilMeshAssetID1P;
    dst->SecondExtraAssetID1P = src->SecondExtraAssetID1P;
    dst->SecondExtraAssetID3P = src->SecondExtraAssetID3P;
    dst->SecondExtraAssetIDUI = src->SecondExtraAssetIDUI;
    dst->SpriteScale = src->SpriteScale;
    dst->SraLineEffectScale = src->SraLineEffectScale;
    dst->SraPointEffectAssetID = src->SraPointEffectAssetID;
}



std::vector<WeaponConfFields*> weaponConfCopyAll;

// CRASHFIX: scalar-only copy (same dangling-pointer reason as above).
// ID / DefWeaponSkinID / DefaultKillBrocast are set separately via fastWeaponConf.
void CopyWeaponConf(WeaponConfFields* dst, WeaponConfFields* src) {
    if (!dst || !src || !Tools::IsPtrValid((void*)dst) || !Tools::IsPtrValid((void*)src)) return;
    dst->Accuracy = src->Accuracy;
    dst->CanEquipOptic = src->CanEquipOptic;
    dst->ColorSubID = src->ColorSubID;
    dst->Control = src->Control;
    dst->Damage = src->Damage;
    dst->ExternalUnVisible = src->ExternalUnVisible;
    dst->FireRate = src->FireRate;
    dst->LOCID_HowToGet = src->LOCID_HowToGet;
    dst->MaxAttach = src->MaxAttach;
    dst->MaxSkill = src->MaxSkill;
    dst->Mobility = src->Mobility;
    dst->Range = src->Range;
    dst->ShowRare = src->ShowRare;
    dst->SuperShowGroup = src->SuperShowGroup;
    dst->WeaponBluePrintType = src->WeaponBluePrintType;
    dst->WinnerCircleAnimID = src->WinnerCircleAnimID;
    dst->BaseWeaponId = src->BaseWeaponId;
    dst->IsDouble = src->IsDouble;
    dst->WinnerCircleWeaponMountType = src->WinnerCircleWeaponMountType;
}


std::vector<VehicleSkinConfFields*> vehicleSkinCopyAll;

// CRASHFIX: scalar-only copy (same dangling-pointer reason as above).
// VehicleId / ColorID stay untouched so the wrong vehicle is never skinned.
void CopyVehicleSkins(VehicleSkinConfFields* dst, VehicleSkinConfFields* src) {
    if (!dst || !src || !Tools::IsPtrValid((void*)dst) || !Tools::IsPtrValid((void*)src)) return;
    dst->DisableInCollection = src->DisableInCollection;
    dst->ExternalUnVisible = src->ExternalUnVisible;
    dst->GoGetPos = src->GoGetPos;
    dst->IsAutoDemolition = src->IsAutoDemolition;
    dst->LockedShowOrder = src->LockedShowOrder;
    dst->ShowInBag = src->ShowInBag;
    dst->ShowRare = src->ShowRare;
    dst->SkinMusicsID = src->SkinMusicsID;
    dst->SkinStyle = src->SkinStyle;
    dst->CurrencyID = src->CurrencyID;
    dst->MusicsID = src->MusicsID;
    dst->NewVehicleResId = src->NewVehicleResId;
    dst->RoomShowScale = src->RoomShowScale;
    dst->SellPrice = src->SellPrice;
    dst->SkinExtraMesh = src->SkinExtraMesh;
    dst->SkinParam = src->SkinParam;
    dst->SkinParam2 = src->SkinParam2;
    dst->SkinParam3 = src->SkinParam3;
    dst->UILowModel = src->UILowModel;
}


std::vector<WeaponConfExtraFields*> weaponConfExtras;

// CRASHFIX: scalar-only copy (same dangling-pointer reason as above).
void CopyWeaponConfExtra(WeaponConfExtraFields* dst, WeaponConfExtraFields* src) {
    if (!dst || !src || !Tools::IsPtrValid((void*)dst) || !Tools::IsPtrValid((void*)src)) return;
    dst->DefaultMythicArmor = src->DefaultMythicArmor;
    dst->DefaultMythicSig = src->DefaultMythicSig;
    dst->GoGetPos = src->GoGetPos;
    dst->SecondTab = src->SecondTab;
    dst->ThirdTab = src->ThirdTab;
    dst->DefaultDeadReplayEffectId = src->DefaultDeadReplayEffectId;
    dst->DefaultKillEffectId = src->DefaultKillEffectId;
    dst->FireEffectGroupID = src->FireEffectGroupID;
}



//========================={ copy all }========================





struct SkinData {
    uint8_t           SkinStyle;
    int               NewVehicleResId;
    int               SkinExtraMesh;
    int               SkinParam;
    int               SkinParam2;
    int               SkinParam3;
    int               UILowModel;
    void* PreloadRes;       
    void* RoomShowAction;   
    Array<int> ** SkinParams;       
};
std::map<int, VehicleSkinConfFields> savedVehicleSkins;



static char searchQuery[256] = ICON_MYTHIC;   
static char searchQuery2[256] = ICON_MYTHIC;   
static char searchQuery3[256] = ICON_LEGENDARY;   
static char searchQuery4[256] = ICON_MYTHIC;   
static char searchQuery5[256] = ICON_MYTHIC;   


bool loadskinhack = false;
std::atomic<bool> loadSks{false};
bool loadCharacter = false;
bool isLoad = false;
bool loadFastSkin = false;
bool loadFastChar = false;

std::string lastKnownName = "";
int emptyNameCount = 0; 


struct itemInfo {
    std::string itemName;
    std::array<int, 5> Item2Inventory;
    std::array<int, 4> WeaponConf;
    std::array<int, 10> WeaponExtra; // Fits everything stored (extraOrig through sightMythic3)
    std::array<int, 2> WeaponAsset;
    std::array<int, 3> ItemResInt;
    std::array<unsigned short, 4> ItemRes;
    std::vector<WeaponPartAsset*> weaponsParts;
    std::vector<WeaponConfExtraFields*> weaponConfExtras;
    std::vector<WeaponConfFields*> weaponConfCopyAll;
};
std::vector<itemInfo> itemData;

std::set<int> fireAll; 
std::set<int> killAll; 

struct pushItems {
    std::string AName = "";
    void* conf = nullptr; // nullptr is preferred over 0 for pointers
    int baseID = 0;
    int confID = 0;
    int eWeaponName = 0;
    int itemBase = 0;
    int itemBaseModified = 0;
    int confcolorID = 0;
    int itemIDskin2 = 0;
    int itemIDskin3 = 0;
    int confbaseskin = 0;
    int confColorID = 0;
    int confSkinID = 0;
    int confBrocastID = 0;
    int extraOrig = 0;
    int deadReplay = 0;
    int killEffect = 0;
    int killEffect2 = 0;
    int killEffect3 = 0;
    int mythicArmor1 = 0;
    int mythicArmor2 = 0;
    int sightMythic = 0;
    int sightMythic1 = 0;
    int sightMythic2 = 0;
    int sightMythic3 = 0;
    int xItem1 = 0;
    int xItem2 = 0;
    int xItem3 = 0;
    unsigned short spr1 = 0;
    unsigned short spr2 = 0;
    unsigned short spr3 = 0;
    unsigned short spr4 = 0;
    int assetID = 0;
    int fireIds = 0;
    std::vector<WeaponPartAsset*> weaponsParts;
    std::vector<WeaponConfExtraFields*> weaponConfExtras;
    std::vector<WeaponConfFields*> weaponConfCopyAll;
};
std::vector<pushItems> getItemsP;


struct pushItem2 {
    int id = 0;
    int asset = 0;
    int iconid = 0;
};
std::vector<pushItem2> getItem2;
      
struct pushLethal {
    int base = 0;
    int skin = 0;
    std::string getName = "";
    
};
std::vector<pushLethal> getLethal;

struct push2Lethal {
    int asset = 0;
    int iconId = 0;
};
std::vector<push2Lethal> getLehtal2;

                                
std::unordered_map<std::string, int> nameCountMap;
std::unordered_map<std::string, int> nameCountChar;



struct charInfo {
    std::string charName;
    std::array<int, 14> charModel;
    std::array<int, 3> charRes;
    std::array<unsigned short, 4> charRes2;
    std::array<int, 9> charRole;
    std::array<int, 2> charPack;
    std::array<int, 1> charExe;
    std::array<int, 1> charWatch;
};

std::vector<charInfo> charData;



struct watcher {
    std::string watchname;
    int watchvalue;
};
std::vector<watcher> watch;

struct deadbox {
    std::string deadname;
    std::array<int, 6> dead;
};
std::vector<deadbox> deadboxF;




struct exeChar {
     bool IsGeneric; // 0x10 NEW (GarenaNew)
     int BelongRoleID; // 0x14
	 float DoDamageTime; // 0x18
	 float Duration; // 0x1C
	 int ExecutionID; // 0x20
	 int ExecutionID_3p; // 0x24
	 int ID; // 0x28
	 int MaxKillRange; // 0x2C NEW (GarenaNew)
	 int UpgradeExecutionID; // 0x30 NEW (GarenaNew)
	 int UpgradeExecutionID_3p; // 0x34 NEW (GarenaNew)
};
std::vector<exeChar> CharEexe;






struct WeaponCamos {
    std::string name;
    int TextureAssetID = 0;
    int TextureSpecialAssetID = 0;
    int CamoID = 0;
    void* camoConfigPtr = nullptr;
};
std::vector<WeaponCamos> WeaponCams;

struct GetCharacterID {
    int assetID = 0;
    int goodID = 0;
    int ass1 = 0;
    int ass2 = 0;
    unsigned long long seq = 0; // capture order: higher = more recently captured soldier
};
inline std::unordered_map<int, GetCharacterID> getCterID;
inline std::mutex getCterIDMutex; // Dagdag na mutex para sa Thread Safety




#include <string>
#include <cstdint>

struct MyIl2CppString {
    void* klass;
    void* monitor;
    int32_t length;
    char16_t chars[128]; // Buffer para sa pangalan ng camo
};

std::string ReadHalfString(uintptr_t nameAdd) {

    // Raw deref without validation used to crash on recycled pointers.
    if (!Tools::IsPtrValid((void*)nameAdd)) return "";
    uintptr_t aLen = nameAdd + 0x10;
    if (!Tools::IsPtrValid((void*)aLen)) return "";
    uint8_t rawLength = *(uint8_t*)aLen;
    
    // Safety check: if length is 0 or exceeds the buffer, bail out
    if (rawLength == 0 || rawLength >= 128) return "";

    // 3. Grab the start of the characters at offset 0x12 (raw bytes)
    uint8_t* srcBytes = (uint8_t*)(nameAdd + 0x12);
    if (!Tools::IsPtrValid((void*)srcBytes)) return "";

    // 4. Build a temporary Il2Cpp String struct on the stack
    MyIl2CppString fake_il2cpp_str;
    fake_il2cpp_str.klass = nullptr;   
    fake_il2cpp_str.monitor = nullptr;
    fake_il2cpp_str.length = rawLength;

    // Copy the bytes, converting to the UTF-16 (char16_t) layout the struct needs
    for (int i = 0; i < rawLength; i++) {
        fake_il2cpp_str.chars[i] = (char16_t)srcBytes[i];
    }
    fake_il2cpp_str.chars[rawLength] = u'\0'; // NUL-terminate so the end is clean

    // 5. Cast the fake struct address to your framework's 'String*'
    String* targetStr = (String*)&fake_il2cpp_str;
    
    // 6. Return it through your CString() function
    return targetStr->CString();
}





// Thread-local variables for the signal trap
static thread_local sigjmp_buf g_GetNameJumpEnv;
static thread_local bool g_IsInsideGetName = false;

static void GetNameSignalHandler(int sig) {
    if (g_IsInsideGetName) {
        siglongjmp(g_GetNameJumpEnv, 1);
    }
}

std::string GetNameString(uintptr_t off, void *getadd) {
    // 1. Basic pointer range at validity check
    if (!getadd || (uintptr_t)getadd < 0x10000 || !Tools::IsPtrValid(getadd)) {
        return "";
    }

    // 2. Tiyaking valid ang function offset pointer
    if (!off || off < 0x10000) {
        return "";
    }

    // Make sure the il2cpp base address is added when only an RVA offset is passed:
    // uintptr_t finalFuncAddr = il2cpp_base + off; // <-- GAMITIN ITO KUNG RVA ANG OFF
    uintptr_t finalFuncAddr = off; 

    if (!Tools::IsPtrValid((void*)finalFuncAddr)) {
        return "";
    }

    auto getC = reinterpret_cast<String *(*)(void *)>(finalFuncAddr);

    String* volatile getV = nullptr;

    // 3. crash trap (shared guard)
    volatile bool invocationSuccess = false;
    {
        SafeSig::Scope sc;
        if (sigsetjmp(sc.env, 1) == 0) {
            sc.arm();
            getV = getC(getadd);
            invocationSuccess = true;
        } else {
            getV = nullptr;
            invocationSuccess = false;
        }
    }

    if (!invocationSuccess || !getV || !Tools::IsPtrValid((void*)getV)) {
        return "";
    }

    // 4. read string under the same guard
    std::string result = "";
    {
        SafeSig::Scope sc2;
        if (sigsetjmp(sc2.env, 1) != 0) return "";
        sc2.arm();
        int length = getV->length;
        if (length > 0 && length < 256) {
            result = getV->CString();
        }
    }

    return result;
}




std::unordered_map<int, Item2InventoryFields*> fastItem2;
std::unordered_map<int, WeaponConfFields*> fastWeaponConf;
std::unordered_map<int, WeaponConfExtraFields*> fastWeaponExtra;
std::unordered_map<int, WeaponAssetGroupFields*> fastWeaponAssetGroup;
std::unordered_map<int, ItemResourceFields*> fastItemResource;

std::unordered_map<int, CharacterModelFields*> fastCharacterModel;
std::unordered_map<int, RoleConfFields*> fastRoleConf;
std::unordered_map<int, RolePackFields*> fastRolePack;

std::unordered_map<int, exeChar*> fastexeChar;

std::unordered_map<int, std::vector<WeaponPartAsset*>> fastWeaponParts;

std::unordered_map<int, ItemResourceFields*> itemResourceMap;
std::unordered_map<int, ItemResourceFields*> resMap;
std::unordered_map<int, int> resModelId;

        

struct watchChar {
    std::string name;
    int baseID;
};
std::unordered_map<int, std::vector<watchChar>> fastWatchChar;




//static int m_WeaponID = 0;
static int CassetID = 0;
static int CgoodID = 0;


std::atomic<int> m_WeaponID{0};
std::atomic<bool> isWeaponChanged{false};
std::unordered_map<int, std::tuple<int, int, int>> inventoryCache;

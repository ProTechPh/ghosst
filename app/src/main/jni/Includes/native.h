

struct MemoryStruct {
    char *memory;
    size_t size;
};

static size_t WriteMemoryCallback(void *contents, size_t size, size_t nmemb, void *userp) {
    size_t realsize = size * nmemb;
    auto *mem = (struct MemoryStruct *) userp;

    mem->memory = (char *) realloc(mem->memory, mem->size + realsize + 1);
    if (mem->memory == nullptr) {
        return 0;
    }

    memcpy(&(mem->memory[mem->size]), contents, realsize);
    mem->size += realsize;
    mem->memory[mem->size] = 0;

    return realsize;
}

//====================================== NATIVE AREA ====================================

JNIEnv* GetJNIEnv() {
    JNIEnv* env = nullptr;
    if (VM->GetEnv((void**)&env, JNI_VERSION_1_6) != JNI_OK) {
        if (VM->AttachCurrentThread(&env, nullptr) != JNI_OK) {
            return nullptr; 
        }
    }
    return env;
}

jobject GetCurrentActivity() {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return nullptr;
    }
    
    // Hanapin ang ActivityThread
    jclass activityThreadClass = env->FindClass("android/app/ActivityThread");
    jmethodID currentActivityThreadMethod = env->GetStaticMethodID(activityThreadClass, "currentActivityThread", "()Landroid/app/ActivityThread;");
    jobject activityThreadObj = env->CallStaticObjectMethod(activityThreadClass, currentActivityThreadMethod);

    // Kunin ang mActivities field (ito ay isang Map ng lahat ng activities)
    jfieldID mActivitiesField = env->GetFieldID(activityThreadClass, "mActivities", "Landroid/util/ArrayMap;");
    jobject mActivitiesObj = env->GetObjectField(activityThreadObj, mActivitiesField);

    // Gamit ang reflection, kukunin natin ang value mula sa ArrayMap
    jclass arrayMapClass = env->FindClass("android/util/ArrayMap");
    jmethodID valueAtMethod = env->GetMethodID(arrayMapClass, "valueAt", "(I)Ljava/lang/Object;");
    jmethodID sizeMethod = env->GetMethodID(arrayMapClass, "size", "()I");

    int size = env->CallIntMethod(mActivitiesObj, sizeMethod);

    for (int i = 0; i < size; i++) {
        jobject clientRecord = env->CallObjectMethod(mActivitiesObj, valueAtMethod, i);
        jclass clientRecordClass = env->GetObjectClass(clientRecord);
        jfieldID activityField = env->GetFieldID(clientRecordClass, "activity", "Landroid/app/Activity;");
        jobject activityObj = env->GetObjectField(clientRecord, activityField);
        
        // I-return ang unang makitang activity (karaniwan ay ang MainActivity mo)
        return activityObj;
    }
    return nullptr;
}





const char *GetAndroidID(JNIEnv *env, jobject context) {
    
        jclass contextClass = env->FindClass(/*android/content/Context*/ StrEnc("`L+&0^[S+-:J^$,r9q92(as", "\x01\x22\x4F\x54\x5F\x37\x3F\x7C\x48\x42\x54\x3E\x3B\x4A\x58\x5D\x7A\x1E\x57\x46\x4D\x19\x07", 23).c_str());
        jmethodID getContentResolverMethod = env->GetMethodID(contextClass, /*getContentResolver*/ StrEnc("E8X\\7r7ys_Q%JS+L+~", "\x22\x5D\x2C\x1F\x58\x1C\x43\x1C\x1D\x2B\x03\x40\x39\x3C\x47\x3A\x4E\x0C", 18).c_str(), /*()Landroid/content/ContentResolver;*/ StrEnc("8^QKmj< }5D:9q7f.BXkef]A*GYLNg}B!/L", "\x10\x77\x1D\x2A\x03\x0E\x4E\x4F\x14\x51\x6B\x59\x56\x1F\x43\x03\x40\x36\x77\x28\x0A\x08\x29\x24\x44\x33\x0B\x29\x3D\x08\x11\x34\x44\x5D\x77", 35).c_str());
        jclass settingSecureClass = env->FindClass(/*android/provider/Settings$Secure*/ StrEnc("T1yw^BCF^af&dB_@Raf}\\FS,zT~L(3Z\"", "\x35\x5F\x1D\x05\x31\x2B\x27\x69\x2E\x13\x09\x50\x0D\x26\x3A\x32\x7D\x32\x03\x09\x28\x2F\x3D\x4B\x09\x70\x2D\x29\x4B\x46\x28\x47", 32).c_str());
        jmethodID getStringMethod = env->GetStaticMethodID(settingSecureClass, /*getString*/ StrEnc("e<F*J5c0Y", "\x02\x59\x32\x79\x3E\x47\x0A\x5E\x3E", 9).c_str(), /*(Landroid/content/ContentResolver;Ljava/lang/String;)Ljava/lang/String;*/ StrEnc("$6*%R*!XO\"m18o,0S!*`uI$IW)l_/_knSdlRiO1T`2sH|Ouy__^}%Y)JsQ:-\"(2_^-$i{?H", "\x0C\x7A\x4B\x4B\x36\x58\x4E\x31\x2B\x0D\x0E\x5E\x56\x1B\x49\x5E\x27\x0E\x69\x0F\x1B\x3D\x41\x27\x23\x7B\x09\x2C\x40\x33\x1D\x0B\x21\x5F\x20\x38\x08\x39\x50\x7B\x0C\x53\x1D\x2F\x53\x1C\x01\x0B\x36\x31\x39\x46\x0C\x15\x43\x2B\x05\x30\x15\x41\x43\x46\x55\x70\x0D\x59\x56\x00\x15\x58\x73", 71).c_str());

        auto obj = env->CallObjectMethod(context, getContentResolverMethod);
        auto str = (jstring) env->CallStaticObjectMethod(settingSecureClass, getStringMethod, obj, env->NewStringUTF(/*android_id*/ StrEnc("ujHO)8OfOE", "\x14\x04\x2C\x3D\x46\x51\x2B\x39\x26\x21", 10).c_str()));
        return env->GetStringUTFChars(str, 0);
    }

    const char *GetDeviceModel() {
        JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }
    
        jclass buildClass = env->FindClass(/*android/os/Build*/ StrEnc("m5I{GKGWBP-VOxkA", "\x0C\x5B\x2D\x09\x28\x22\x23\x78\x2D\x23\x02\x14\x3A\x11\x07\x25", 16).c_str());
        jfieldID modelId = env->GetStaticFieldID(buildClass, /*MODEL*/ StrEnc("|}[q:", "\x31\x32\x1F\x34\x76", 5).c_str(), /*Ljava/lang/String;*/ StrEnc(".D:C:ETZ1O-Ib&^h.Y", "\x62\x2E\x5B\x35\x5B\x6A\x38\x3B\x5F\x28\x02\x1A\x16\x54\x37\x06\x49\x62", 18).c_str());

        auto str = (jstring) env->GetStaticObjectField(buildClass, modelId);
        return env->GetStringUTFChars(str, 0);
    }

    const char *GetDeviceBrand() {
        JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }
    
        jclass buildClass = env->FindClass(/*android/os/Build*/ StrEnc("0iW=2^>0zTRB!B90", "\x51\x07\x33\x4F\x5D\x37\x5A\x1F\x15\x27\x7D\x00\x54\x2B\x55\x54", 16).c_str());
        jfieldID modelId = env->GetStaticFieldID(buildClass, /*BRAND*/ StrEnc("@{[FP", "\x02\x29\x1A\x08\x14", 5).c_str(), /*Ljava/lang/String;*/ StrEnc(".D:C:ETZ1O-Ib&^h.Y", "\x62\x2E\x5B\x35\x5B\x6A\x38\x3B\x5F\x28\x02\x1A\x16\x54\x37\x06\x49\x62", 18).c_str());

        auto str = (jstring) env->GetStaticObjectField(buildClass, modelId);
        return env->GetStringUTFChars(str, 0);
    }

    const char *GetPackageName(JNIEnv *env, jobject context) {
    jclass contextClass = env->FindClass(/*android/content/Context*/ StrEnc("`L+&0^[S+-:J^$,r9q92(as", "\x01\x22\x4F\x54\x5F\x37\x3F\x7C\x48\x42\x54\x3E\x3B\x4A\x58\x5D\x7A\x1E\x57\x46\x4D\x19\x07", 23).c_str());
    jmethodID getPackageNameId = env->GetMethodID(contextClass, /*getPackageName*/ StrEnc("YN4DaP)!{wRGN}", "\x3E\x2B\x40\x14\x00\x33\x42\x40\x1C\x12\x1C\x26\x23\x18", 14).c_str(), /*()Ljava/lang/String;*/ StrEnc("VnpibEspM(b]<s#[9cQD", "\x7E\x47\x3C\x03\x03\x33\x12\x5F\x21\x49\x0C\x3A\x13\x20\x57\x29\x50\x0D\x36\x7F", 20).c_str());

    auto str = (jstring) env->CallObjectMethod(context, getPackageNameId);
    return env->GetStringUTFChars(str, 0);
    }

    const char *GetDeviceUniqueIdentifier(const char *uuid) {
        
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }
        jclass uuidClass = env->FindClass(/*java/util/UUID*/ StrEnc("B/TxJ=3BZ_]SFx", "\x28\x4E\x22\x19\x65\x48\x47\x2B\x36\x70\x08\x06\x0F\x3C", 14).c_str());

        auto len = strlen(uuid);

        jbyteArray myJByteArray = env->NewByteArray(len);
        env->SetByteArrayRegion(myJByteArray, 0, len, (jbyte *) uuid);

        jmethodID nameUUIDFromBytesMethod = env->GetStaticMethodID(uuidClass, /*nameUUIDFromBytes*/ StrEnc("P6LV|'0#A+zQmoat,", "\x3E\x57\x21\x33\x29\x72\x79\x67\x07\x59\x15\x3C\x2F\x16\x15\x11\x5F", 17).c_str(), /*([B)Ljava/util/UUID;*/ StrEnc("sW[\"Q[W3,7@H.vT0) xB", "\x5B\x0C\x19\x0B\x1D\x31\x36\x45\x4D\x18\x35\x3C\x47\x1A\x7B\x65\x7C\x69\x3C\x79", 20).c_str());
        jmethodID toStringMethod = env->GetMethodID(uuidClass, /*toString*/ StrEnc("2~5292eW", "\x46\x11\x66\x46\x4B\x5B\x0B\x30", 8).c_str(), /*()Ljava/lang/String;*/ StrEnc("P$BMc' #j?<:myTh_*h0", "\x78\x0D\x0E\x27\x02\x51\x41\x0C\x06\x5E\x52\x5D\x42\x2A\x20\x1A\x36\x44\x0F\x0B", 20).c_str());

        auto obj = env->CallStaticObjectMethod(uuidClass, nameUUIDFromBytesMethod, myJByteArray);
        auto str = (jstring) env->CallObjectMethod(obj, toStringMethod);
        return env->GetStringUTFChars(str, 0);
    }

    const char *getOsVersion() {
        JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }
    jclass buildClass = env->FindClass(/*android/os/Build$VERSION*/ StrEnc("M>T3od&<bR]@82`XT:e]e]8x", "\x2c\x50\x30\x41\x0\xd\x42\x13\xd\x21\x72\x2\x4d\x5b\xc\x3c\x70\x6c\x20\xf\x36\x14\x77\x36", 24).c_str());
    jfieldID modelId = env->GetStaticFieldID(buildClass, /*RELEASE*/ StrEnc("~3v 02J", "\x2c\x76\x3a\x65\x71\x61\xf", 7).c_str(), /*Ljava/lang/String;*/ StrEnc(".D:C:ETZ1O-Ib&^h.Y", "\x62\x2E\x5B\x35\x5B\x6A\x38\x3B\x5F\x28\x02\x1A\x16\x54\x37\x06\x49\x62", 18).c_str());

    auto str = (jstring) env->GetStaticObjectField(buildClass, modelId);
    return env->GetStringUTFChars(str, 0);
}


void ShowAlert(const char* title, const char* message) {
    JNIEnv* env = GetJNIEnv();
    if (!env) return;

    // Kunin ang mismong Activity (hindi Application Context)
    jobject activity = GetCurrentActivity(); 
    if (!activity) return;

    // Para sigurado, gagamit tayo ng Handler/Runnable logic sa C++
    // Pero ang pinakamadaling paraan para sa setup mo ay i-call ang 
    // AlertDialog Builder sa loob ng isang scope na tinitiyak na UI thread ito.
    
    // Setup ng Strings
    jstring jTitle = env->NewStringUTF(title);
    jstring jMsg = env->NewStringUTF(message);
    jstring jOk = env->NewStringUTF("OK");

    // AlertDialog.Builder builder = new AlertDialog.Builder(activity);
    jclass builderClass = env->FindClass("android/app/AlertDialog$Builder");
    jmethodID builderConstructor = env->GetMethodID(builderClass, "<init>", "(Landroid/content/Context;)V");
    jobject builderObj = env->NewObject(builderClass, builderConstructor, activity);

    // builder.setTitle(title).setMessage(message).setPositiveButton("OK", null).show();
    jmethodID setTitleMethod = env->GetMethodID(builderClass, "setTitle", "(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;");
    env->CallObjectMethod(builderObj, setTitleMethod, jTitle);

    jmethodID setMessageMethod = env->GetMethodID(builderClass, "setMessage", "(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;");
    env->CallObjectMethod(builderObj, setMessageMethod, jMsg);

    jmethodID setPositiveButtonMethod = env->GetMethodID(builderClass, "setPositiveButton", "(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;");
    env->CallObjectMethod(builderObj, setPositiveButtonMethod, jOk, NULL);

    jmethodID showMethod = env->GetMethodID(builderClass, "show", "()Landroid/app/AlertDialog;");
    env->CallObjectMethod(builderObj, showMethod);
}




std::string GetFilesDirPath() {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }

    jclass activityThreadClass = env->FindClass("android/app/ActivityThread");
    if (!activityThreadClass) {
        LOGE("Failed to find android/app/ActivityThread");
        return "";
    }

    jmethodID currentActivityThreadMethod = env->GetStaticMethodID(
        activityThreadClass, "currentActivityThread", "()Landroid/app/ActivityThread;");
    jobject activityThread = env->CallStaticObjectMethod(activityThreadClass, currentActivityThreadMethod);
    if (!activityThread) {
        LOGE("Failed to get current ActivityThread");
        return "";
    }

    jmethodID getApplicationMethod = env->GetMethodID(
        activityThreadClass, "getApplication", "()Landroid/app/Application;");
    jobject application = env->CallObjectMethod(activityThread, getApplicationMethod);
    if (!application) {
        LOGE("Failed to get Application instance");
        return "";
    }

    jclass contextClass = env->GetObjectClass(application);
    jmethodID getFilesDirMethod = env->GetMethodID(contextClass, "getFilesDir", "()Ljava/io/File;");
    jobject filesDir = env->CallObjectMethod(application, getFilesDirMethod);
    if (!filesDir) {
        LOGE("Failed to get filesDir");
        return "";
    }

    jclass fileClass = env->GetObjectClass(filesDir);
    jmethodID getAbsolutePathMethod = env->GetMethodID(fileClass, "getAbsolutePath", "()Ljava/lang/String;");
    jstring absolutePath = static_cast<jstring>(env->CallObjectMethod(filesDir, getAbsolutePathMethod));
    if (!absolutePath) {
        LOGE("Failed to get absolute path");
        return "";
    }

    const char* pathChars = env->GetStringUTFChars(absolutePath, nullptr);
    std::string path(pathChars);
    env->ReleaseStringUTFChars(absolutePath, pathChars);

    env->DeleteLocalRef(activityThread);
    env->DeleteLocalRef(application);
    env->DeleteLocalRef(contextClass);
    env->DeleteLocalRef(filesDir);
    env->DeleteLocalRef(fileClass);
    env->DeleteLocalRef(absolutePath);

    return path;
}




std::string GetSharedPrefsPath() {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }

    jclass activityThreadClass = env->FindClass("android/app/ActivityThread");
    if (!activityThreadClass) {
        LOGE("Failed to find android/app/ActivityThread");
        return "";
    }

    jmethodID currentActivityThreadMethod = env->GetStaticMethodID(
        activityThreadClass, "currentActivityThread", "()Landroid/app/ActivityThread;");
    jobject activityThread = env->CallStaticObjectMethod(activityThreadClass, currentActivityThreadMethod);
    if (!activityThread) {
        LOGE("Failed to get current ActivityThread");
        return "";
    }

    jmethodID getApplicationMethod = env->GetMethodID(
        activityThreadClass, "getApplication", "()Landroid/app/Application;");
    jobject application = env->CallObjectMethod(activityThread, getApplicationMethod);
    if (!application) {
        LOGE("Failed to get Application instance");
        return "";
    }

    jclass contextClass = env->GetObjectClass(application);
    jmethodID getFilesDirMethod = env->GetMethodID(contextClass, "getFilesDir", "()Ljava/io/File;");
    jobject filesDir = env->CallObjectMethod(application, getFilesDirMethod);
    if (!filesDir) {
        LOGE("Failed to get filesDir");
        return "";
    }

    jclass fileClass = env->GetObjectClass(filesDir);
    jmethodID getParentFileMethod = env->GetMethodID(fileClass, "getParentFile", "()Ljava/io/File;");
    jobject parentFile = env->CallObjectMethod(filesDir, getParentFileMethod);
    if (!parentFile) {
        LOGE("Failed to get parent directory of filesDir");
        return "";
    }

    jmethodID getAbsolutePathMethod = env->GetMethodID(fileClass, "getAbsolutePath", "()Ljava/lang/String;");
    jstring absolutePath = static_cast<jstring>(env->CallObjectMethod(parentFile, getAbsolutePathMethod));
    if (!absolutePath) {
        LOGE("Failed to get absolute path of shared preferences directory");
        return "";
    }

    const char* pathChars = env->GetStringUTFChars(absolutePath, nullptr);
    std::string path(pathChars);
    env->ReleaseStringUTFChars(absolutePath, pathChars);

    env->DeleteLocalRef(activityThread);
    env->DeleteLocalRef(application);
    env->DeleteLocalRef(contextClass);
    env->DeleteLocalRef(filesDir);
    env->DeleteLocalRef(fileClass);
    env->DeleteLocalRef(parentFile);
    env->DeleteLocalRef(absolutePath);

    return path + "/shared_prefs";
}



std::string GetDataPath() {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }

    jclass activityThreadClass = env->FindClass("android/app/ActivityThread");
    if (!activityThreadClass) {
        LOGE("Failed to find android/app/ActivityThread");
        return "";
    }

    jmethodID currentActivityThreadMethod = env->GetStaticMethodID(
        activityThreadClass, "currentActivityThread", "()Landroid/app/ActivityThread;");
    jobject activityThread = env->CallStaticObjectMethod(activityThreadClass, currentActivityThreadMethod);
    if (!activityThread) {
        LOGE("Failed to get current ActivityThread");
        return "";
    }

    jmethodID getApplicationMethod = env->GetMethodID(
        activityThreadClass, "getApplication", "()Landroid/app/Application;");
    jobject application = env->CallObjectMethod(activityThread, getApplicationMethod);
    if (!application) {
        LOGE("Failed to get Application instance");
        return "";
    }

    jclass contextClass = env->GetObjectClass(application);
    jmethodID getFilesDirMethod = env->GetMethodID(contextClass, "getFilesDir", "()Ljava/io/File;");
    jobject filesDir = env->CallObjectMethod(application, getFilesDirMethod);
    if (!filesDir) {
        LOGE("Failed to get filesDir");
        return "";
    }

    jclass fileClass = env->GetObjectClass(filesDir);
    jmethodID getParentFileMethod = env->GetMethodID(fileClass, "getParentFile", "()Ljava/io/File;");
    jobject parentFile = env->CallObjectMethod(filesDir, getParentFileMethod);
    if (!parentFile) {
        LOGE("Failed to get parent directory of filesDir");
        return "";
    }

    jmethodID getAbsolutePathMethod = env->GetMethodID(fileClass, "getAbsolutePath", "()Ljava/lang/String;");
    jstring absolutePath = static_cast<jstring>(env->CallObjectMethod(parentFile, getAbsolutePathMethod));
    if (!absolutePath) {
        LOGE("Failed to get absolute path of shared preferences directory");
        return "";
    }

    const char* pathChars = env->GetStringUTFChars(absolutePath, nullptr);
    std::string path(pathChars);
    env->ReleaseStringUTFChars(absolutePath, pathChars);

    env->DeleteLocalRef(activityThread);
    env->DeleteLocalRef(application);
    env->DeleteLocalRef(contextClass);
    env->DeleteLocalRef(filesDir);
    env->DeleteLocalRef(fileClass);
    env->DeleteLocalRef(parentFile);
    env->DeleteLocalRef(absolutePath);

    return path + "/";
}



std::string GetCacheDir() {
    JNIEnv* env = GetJNIEnv(); // Siguraduhin may function ka na nagbabalik ng JNIEnv*
    if (!env) {
        LOGE("Failed to get JNIEnv");
        return "";
    }

    // Get current ActivityThread
    jclass activityThreadClass = env->FindClass("android/app/ActivityThread");
    if (!activityThreadClass) {
        LOGE("Failed to find android/app/ActivityThread");
        return "";
    }

    jmethodID currentActivityThreadMethod = env->GetStaticMethodID(
        activityThreadClass, "currentActivityThread", "()Landroid/app/ActivityThread;");
    jobject activityThread = env->CallStaticObjectMethod(activityThreadClass, currentActivityThreadMethod);
    if (!activityThread) {
        LOGE("Failed to get current ActivityThread");
        return "";
    }

    // Get Application
    jmethodID getApplicationMethod = env->GetMethodID(
        activityThreadClass, "getApplication", "()Landroid/app/Application;");
    jobject application = env->CallObjectMethod(activityThread, getApplicationMethod);
    if (!application) {
        LOGE("Failed to get Application instance");
        return "";
    }

    // Get CacheDir (File)
    jclass contextClass = env->GetObjectClass(application);
    jmethodID getCacheDirMethod = env->GetMethodID(contextClass, "getCacheDir", "()Ljava/io/File;");
    jobject cacheDir = env->CallObjectMethod(application, getCacheDirMethod);
    if (!cacheDir) {
        LOGE("Failed to get cacheDir");
        return "";
    }

    // Get absolute path
    jclass fileClass = env->GetObjectClass(cacheDir);
    jmethodID getAbsolutePathMethod = env->GetMethodID(fileClass, "getAbsolutePath", "()Ljava/lang/String;");
    jstring absolutePath = (jstring)env->CallObjectMethod(cacheDir, getAbsolutePathMethod);
    if (!absolutePath) {
        LOGE("Failed to get absolute path");
        return "";
    }

    const char* pathChars = env->GetStringUTFChars(absolutePath, nullptr);
    std::string path(pathChars);
    env->ReleaseStringUTFChars(absolutePath, pathChars);

    // Cleanup local refs
    env->DeleteLocalRef(activityThread);
    env->DeleteLocalRef(application);
    env->DeleteLocalRef(contextClass);
    env->DeleteLocalRef(cacheDir);
    env->DeleteLocalRef(fileClass);
    env->DeleteLocalRef(absolutePath);
    env->DeleteLocalRef(activityThreadClass);

    return path + "/";
}



void deleteFolder(const std::string& directory_path) {
    DIR* dir = opendir(directory_path.c_str());
    if (!dir) {
        std::cerr << "Failed to open directory: " << directory_path << std::endl;
        return;
    }

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr) {
        std::string file_name = entry->d_name;

     
        if (file_name == "." || file_name == "..") {
            continue;
        }

        std::string full_path = directory_path + "/" + file_name;

        struct stat statbuf;
        if (stat(full_path.c_str(), &statbuf) == -1) {
            std::cerr << "Failed to get file info: " << full_path << std::endl;
            continue;
        }

        if (S_ISDIR(statbuf.st_mode)) {
            deleteFolder(full_path); 
            if (rmdir(full_path.c_str()) == 0) {
                std::cout << "Directory deleted: " << full_path << std::endl;
            } else {
                std::cerr << "Failed to delete directory: " << full_path << std::endl;
            }
        } else {
           
            if (unlink(full_path.c_str()) == 0) {
                std::cout << "File deleted: " << full_path << std::endl;
            } else {
                std::cerr << "Failed to delete file: " << full_path << std::endl;
            }
        }
    }

    closedir(dir);

   
    if (rmdir(directory_path.c_str()) == 0) {
        std::cout << "Folder deleted successfully: " << directory_path << std::endl;
    } else {
        std::cerr << "Failed to delete folder: " << directory_path << std::endl;
    }
}





void DeepLink(const std::string& url) {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return;
    }

    jclass activityThreadClass = env->FindClass("android/app/ActivityThread");
    if (!activityThreadClass) {
        LOGE("Failed to find android/app/ActivityThread");
        return;
    }

    jmethodID currentActivityThreadMethod = env->GetStaticMethodID(
        activityThreadClass, "currentActivityThread", "()Landroid/app/ActivityThread;");
    jobject activityThread = env->CallStaticObjectMethod(activityThreadClass, currentActivityThreadMethod);
    if (!activityThread) {
        LOGE("Failed to get current ActivityThread");
        return;
    }

    jmethodID getApplicationMethod = env->GetMethodID(
        activityThreadClass, "getApplication", "()Landroid/app/Application;");
    jobject application = env->CallObjectMethod(activityThread, getApplicationMethod);
    if (!application) {
        LOGE("Failed to get Application instance");
        return;
    }

    jclass intentClass = env->FindClass("android/content/Intent");
    jmethodID intentConstructor = env->GetMethodID(intentClass, "<init>", "(Ljava/lang/String;)V");
    jfieldID actionViewField = env->GetStaticFieldID(intentClass, "ACTION_VIEW", "Ljava/lang/String;");
    jstring actionView = (jstring)env->GetStaticObjectField(intentClass, actionViewField);
    jobject intent = env->NewObject(intentClass, intentConstructor, actionView);

    jmethodID setFlagsMethod = env->GetMethodID(intentClass, "setFlags", "(I)Landroid/content/Intent;");
    env->CallObjectMethod(intent, setFlagsMethod, 0x10000000); 

    jclass uriClass = env->FindClass("android/net/Uri");
    jmethodID parseMethod = env->GetStaticMethodID(uriClass, "parse", "(Ljava/lang/String;)Landroid/net/Uri;");
    jstring jUrl = env->NewStringUTF(url.c_str());
    jobject uri = env->CallStaticObjectMethod(uriClass, parseMethod, jUrl);
    jmethodID setDataMethod = env->GetMethodID(intentClass, "setData", "(Landroid/net/Uri;)Landroid/content/Intent;");
    env->CallObjectMethod(intent, setDataMethod, uri);

    jclass contextClass = env->GetObjectClass(application);
    jmethodID startActivityMethod = env->GetMethodID(contextClass, "startActivity", "(Landroid/content/Intent;)V");
    env->CallVoidMethod(application, startActivityMethod, intent);

    env->DeleteLocalRef(activityThread);
    env->DeleteLocalRef(application);
    env->DeleteLocalRef(intentClass);
    env->DeleteLocalRef(intent);
    env->DeleteLocalRef(actionView);
    env->DeleteLocalRef(uriClass);
    env->DeleteLocalRef(jUrl);
    env->DeleteLocalRef(uri);
    env->DeleteLocalRef(contextClass);
}



std::string getPackageName() {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }
   
    jclass activityClass = env->FindClass("android/app/Activity");
    if (activityClass == nullptr) {
        std::cerr << "Activity class not found!" << std::endl;
        return "";
    }

   
    jmethodID methodId = env->GetMethodID(activityClass, "getPackageName", "()Ljava/lang/String;");
    if (methodId == nullptr) {
        std::cerr << "getPackageName method not found!" << std::endl;
        return "";
    }

    
    jobject activityObj = env->CallObjectMethod(activityClass, methodId);
    jstring packageName = (jstring) activityObj;

    
    const char* packageNameC = env->GetStringUTFChars(packageName, NULL);
    std::string packageNameStr(packageNameC);
    env->ReleaseStringUTFChars(packageName, packageNameC);

    return packageNameStr;
}



jobject GetAndroidContext(JavaVM* vm) {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return nullptr;
    }

    jclass activityThreadClass = env->FindClass("android/app/ActivityThread");
    if (!activityThreadClass) return nullptr;

    jmethodID currentActivityThread = env->GetStaticMethodID(activityThreadClass, "currentActivityThread", "()Landroid/app/ActivityThread;");
    jobject atInstance = env->CallStaticObjectMethod(activityThreadClass, currentActivityThread);

    if (!atInstance) return nullptr;

    jmethodID getApplication = env->GetMethodID(activityThreadClass, "getApplication", "()Landroid/app/Application;");
    jobject context = env->CallObjectMethod(atInstance, getApplication);

    return context;
}













//====================================== NOT NATIVE ====================================






bool checkBadModules() {
    FILE* fp = fopen("/proc/self/maps", "r");
    if (!fp) return false;

    char line[512];
    const char* bad[] = {
        "frida",
        "xposed",
        "httpcanary",
        "packetcapture"
    };

    while (fgets(line, sizeof(line), fp)) {
        for (const char* word : bad) {
            if (strstr(line, word)) {
                fclose(fp);
                return true;
            }
        }
    }

    fclose(fp);
    return false;
}




bool findProcess(const std::string& targetProcess) {
    DIR* dir = opendir("/proc");
    if (!dir) {
        std::cerr << "Failed to open /proc directory." << std::endl;
        return false;
    }

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr) {
        if (entry->d_type == DT_DIR && isdigit(entry->d_name[0])) { 
            std::string pid = entry->d_name;
            std::string cmdPath = "/proc/" + pid + "/cmdline";
            std::ifstream cmdFile(cmdPath);
            std::string cmdLine;

            if (cmdFile.is_open()) {
                std::getline(cmdFile, cmdLine);
                if (!cmdLine.empty() && cmdLine.find(targetProcess) != std::string::npos) {
                    closedir(dir);
                    return true; 
                }
            }
        }
    }
    closedir(dir);
    return false; 
}


uintptr_t WaitForLibrary(const char *libraryName) {
    uintptr_t base = 0;
    while ((base = Tools::GetBaseAddress(libraryName)) == 0) {
        sleep(5);  
    }
    return base;
}

void deleteMsdkFiles(const std::string& directory_path) {
    DIR* dir = opendir(directory_path.c_str());
    if (!dir) {
        return;
    }

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr) {
        std::string file_name = entry->d_name;

        if (file_name == "." || file_name == "..") {
            continue;
        }

        std::string full_path = directory_path + "/" + file_name;

        if (unlink(full_path.c_str()) == 0) {
            } else {
            }
        /*
        if (file_name.find("msdk") != std::string::npos) {

            if (unlink(full_path.c_str()) == 0) {
            } else {
            }
        }
        */
    }

    closedir(dir);
}



void clearFilesInDirectory(const std::string &directoryPath) {
    DIR* dir = opendir(directoryPath.c_str());
    if (dir == nullptr) {
        std::cerr << "Failed to open directory: " << directoryPath << std::endl;
        return;
    }

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr) {
        std::string fileName = entry->d_name;
        if (fileName == "." || fileName == "..") {
            continue;  
        }

        std::string fullPath = directoryPath + "/" + fileName;

        struct stat statbuf;
        if (stat(fullPath.c_str(), &statbuf) == 0) {
            if (S_ISDIR(statbuf.st_mode)) {
               
                clearFilesInDirectory(fullPath);  
            } else {
                
                std::ofstream file(fullPath);  
                
            }
        }
    }

    closedir(dir);
}



void copyFile(const std::string& source, const std::string& destination) {
    std::ifstream src(source, std::ios::binary);
    std::ofstream dest(destination, std::ios::binary);

    if (!src || !dest) {
        std::cerr << "Error opening file: " << source << "\n";
        return;
    }

    dest << src.rdbuf();
    std::cout << "Copied: " << source << " -> " << destination << "\n";
}

void copyMsdkFiles(const std::string& source_directory, const std::string& destination_directory) {
    DIR* dir = opendir(source_directory.c_str());
    if (!dir) {
        std::cerr << "Error: Cannot open directory " << source_directory << "\n";
        return;
    }

    
    mkdir(destination_directory.c_str(), 0777);

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr) {
        std::string file_name = entry->d_name;

        if (file_name == "." || file_name == "..") {
            continue;
        }

        std::string source_path = source_directory + "/" + file_name;
        std::string destination_path = destination_directory + "/" + file_name;

        if (file_name.find("msdk") != std::string::npos) {
            copyFile(source_path, destination_path);
        }
    }

    closedir(dir);
}



bool isFileEmpty(const std::string& filename) {
    std::ifstream file(filename);  

    if (!file.is_open()) {
        std::cout << "File not found or cannot be opened!" << std::endl;
        return true;  
    }

    char ch;
    file.get(ch); 
    file.close();

    return !file.good();  
}





bool isWhitelisted(const std::string& path, const std::vector<std::string>& whitelist) {
    for (const auto& allowedPath : whitelist) {
        if (strncmp(path.c_str(), allowedPath.c_str(), allowedPath.length()) == 0) {
            return true;
        }
    }
    return false;
}

void chmodNonWhitelisted(const std::string& basePath, const std::vector<std::string>& whitelist) {
    DIR* dir = opendir(basePath.c_str());
    if (!dir) {
          return;
    }

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr) {
        std::string fileName = entry->d_name;

        if (fileName == "." || fileName == "..") continue;

        std::string fullPath = basePath + "/" + fileName;

        struct stat fileStat;
        if (stat(fullPath.c_str(), &fileStat) == 0 && S_ISDIR(fileStat.st_mode)) {
            if (fullPath.back() == '/') {
                fullPath.pop_back();
            }
        }

        if (!isWhitelisted(fullPath, whitelist)) {
            chmod(fullPath.c_str(), 0000);
        }

        if (stat(fullPath.c_str(), &fileStat) == 0 && S_ISDIR(fileStat.st_mode)) {
            chmodNonWhitelisted(fullPath, whitelist);
        }
    }

    closedir(dir);
}










// --- NETWORK CORE FUNCTION ---
std::string CloudAction(std::string action, std::string filename, std::string dataOrVip = "") {
    struct MemoryStruct chunk;
    chunk.memory = (char *) malloc(1); 
    chunk.size = 0;    

    CURL *curl = curl_easy_init();
    std::string response = "";

    if (curl) {
        // PALITAN MO ITO NG TOTOONG URL NG PHP MO
        std::string fullUrl = std::string(Links::CLOUD_CONFIG_BASE_URL) + "?action=" + action;
        
        if (action == "list") {
            fullUrl += "&vip=" + dataOrVip; 
        } else {
            fullUrl += "&name=" + filename;
        }
        
        curl_easy_setopt(curl, CURLOPT_URL, fullUrl.c_str());
        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, WriteMemoryCallback);
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, (void *)&chunk);

        // Kapag SAVE, gagamit ng POST para i-send ang string content
        if (action == "save") {
            curl_easy_setopt(curl, CURLOPT_POST, 1L);
            curl_easy_setopt(curl, CURLOPT_POSTFIELDS, dataOrVip.c_str()); // dataToUpload ito
            curl_easy_setopt(curl, CURLOPT_POSTFIELDSIZE, dataOrVip.length());
        }

        // Security settings para sa mobile/android
        curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
        curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0L);
        curl_easy_setopt(curl, CURLOPT_TIMEOUT, 10L); 

        CURLcode res = curl_easy_perform(curl);
        if (res == CURLE_OK && chunk.memory) {
            response = chunk.memory;
        }

        if (chunk.memory) free(chunk.memory);
        curl_easy_cleanup(curl);
    }
    return response;
}




// --- GLOBALS ---
static std::vector<std::string> cloudConfigs;
static int selectedIdx = 0;
static char saveNameInput[32] = "AddConfig";
static std::string cloudStatus = "Idle";

void DrawVirtualKeyboard(char* buf, size_t buf_size) {
    const char* keys[] = { 
        "1", "2", "3", "4", "5", "6", "7", "8", "9", "0",
        "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P",
        "A", "S", "D", "F", "G", "H", "J", "K", "L", ".",
        "Z", "X", "C", "V", "B", "N", "M", "_", "-", "BKSP",
        "CLEAR"
    };

    ImVec4 colorTeal = ImVec4(0.00f, 0.59f, 0.53f, 1.00f);
    ImVec4 colorKeyBg = ImVec4(0.16f, 0.18f, 0.21f, 1.00f);

    ImGui::PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(4, 4));
    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 4.0f);
    
    float window_width = ImGui::GetContentRegionAvail().x;
    float button_size = (window_width - (10 * 4)) / 10;

    for (int i = 0; i < 41; i++) {
        if (i > 0 && i % 10 != 0) ImGui::SameLine();
        
        bool isBksp = (strcmp(keys[i], "BKSP") == 0);
        bool isClear = (strcmp(keys[i], "CLEAR") == 0);
        
        ImGui::PushStyleColor(ImGuiCol_Button, isBksp ? ImVec4(0.65f, 0.20f, 0.20f, 1.00f) : colorKeyBg);
        ImGui::PushStyleColor(ImGuiCol_ButtonHovered, colorTeal);
        
        if (ImGui::Button(keys[i], ImVec2(button_size, button_size))) {
            size_t len = strlen(buf);
            if (isBksp) { if (len > 0) buf[len - 1] = '\0'; }
            if (isClear) { buf[0] = '\0'; }
            else { if (len < buf_size - 1) { buf[len] = tolower(keys[i][0]); buf[len + 1] = '\0'; } }
        }
        
        
        ImGui::PopStyleColor(2);
    }
    ImGui::PopStyleVar(2);
}

void RenderCloudMenu() {
    // Premium Colors
    ImVec4 colorTeal      = ImVec4(0.00f, 0.59f, 0.53f, 1.00f);
    ImVec4 colorTealHover = ImVec4(0.00f, 0.73f, 0.66f, 1.00f);
    ImVec4 colorSlateDark = ImVec4(0.08f, 0.09f, 0.10f, 1.00f);
    ImVec4 colorSlateLite = ImVec4(0.15f, 0.17f, 0.18f, 1.00f); // Para sa unselected buttons
    ImVec4 colorText      = ImVec4(0.90f, 0.93f, 0.94f, 1.00f);

    ImGui::PushStyleVar(ImGuiStyleVar_ChildRounding, 8.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 6.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(8, 8));

    ImGui::TextColored(colorTeal, "PREMIUM CLOUD SYSTEM");
    
    // Status Bar
    ImGui::PushStyleColor(ImGuiCol_ChildBg, colorSlateDark);
    ImGui::BeginChild("StatusBar", ImVec2(0, 32), true);
        ImGui::SetCursorPos(ImVec2(8, 6)); 
        ImGui::TextDisabled("STATUS:"); ImGui::SameLine();
        ImGui::TextColored(colorText, "%s", cloudStatus.c_str());
    ImGui::EndChild();
    ImGui::PopStyleColor();

    ImGui::Spacing();

    // REFRESH BUTTON (Full Width)
    ImGui::PushStyleColor(ImGuiCol_Button, colorTeal);
    ImGui::PushStyleColor(ImGuiCol_ButtonHovered, colorTealHover);
    if (ImGui::Button("REFRESH LIST", ImVec2(-1, 38))) {
        cloudStatus = "Fetching...";
        
        // IPASA NATIN ANG getVip BILANG PANGATLONG PARAMETER PARA SA FILTERING
        std::string res = CloudAction("list", "", getVip); 
        
        if (!res.empty()) {
            cloudConfigs.clear();
            std::stringstream ss(res);
            std::string item;
            while (std::getline(ss, item, ',')) { 
                if(!item.empty()) cloudConfigs.push_back(item); 
            }
            cloudStatus = "Sync Complete";
        } else {
            cloudConfigs.clear();
            cloudStatus = "No configs found.";
        }
    }

    
    ImGui::PopStyleColor(2);

    // GRID SELECTION SECTION (Best for Android)
    if (!cloudConfigs.empty()) {
        ImGui::Spacing();
        ImGui::TextDisabled("SELECT CONFIG FILE:");
        
        // Simulan ang Grid Layout
        ImGui::Columns(2, "ConfigGrid", false); // 2 columns, walang border
        
        for (int i = 0; i < cloudConfigs.size(); i++) {
            bool isSelected = (selectedIdx == i);
            
            // Kapag selected, kulay Teal. Kapag hindi, madilim na gray.
            ImGui::PushStyleColor(ImGuiCol_Button, isSelected ? colorTeal : colorSlateLite);
            ImGui::PushStyleColor(ImGuiCol_ButtonHovered, colorTealHover);
            ImGui::PushStyleColor(ImGuiCol_Text, isSelected ? ImVec4(1,1,1,1) : colorText);

            // Gawing square-ish ang buttons para madaling pindutin sa Android
            if (ImGui::Button(cloudConfigs[i].c_str(), ImVec2(-1, 45))) {
                selectedIdx = i;
            }

            ImGui::PopStyleColor(3);
            
            // Lipat sa next column o next row
            ImGui::NextColumn();
        }
        ImGui::Columns(1); // Balik sa 1 column pagkatapos ng grid
        
        ImGui::Spacing();

        // LOAD BUTTON (Gawing kapansin-pansin)
        ImGui::PushStyleColor(ImGuiCol_Button, colorTeal);
        ImGui::PushStyleColor(ImGuiCol_ButtonHovered, colorTealHover);
        if (ImGui::Button("LOAD SELECTED", ImVec2(-1, 42))) {
            cloudStatus = "Loading...";
            std::string data = CloudAction("load", cloudConfigs[selectedIdx]);
            if (!data.empty() && data != "FILE_NOT_FOUND") {
                std::stringstream ss(data);
                std::string line;
                while (std::getline(ss, line)) {
                    if (line.empty()) continue;
                    size_t last = line.find_last_of(' ');
                    size_t second = line.find_last_of(' ', last - 1);
                    if (last != std::string::npos && second != std::string::npos) {
                        std::string key = line.substr(0, second);
                        std::string type = line.substr(second + 1, last - second - 1);
                        std::string val = line.substr(last + 1);

                        if (type == "bool") sBool[key] = (val == "1");
                        else if (type == "float") sFloat[key] = std::stof(val);
                        else if (type == "int") sInt[key] = std::stoi(val);
                    }
                }
                cloudStatus = "Config is loaded.";
            }
        }
        ImGui::PopStyleColor(2);
    }

    ImGui::Spacing(); ImGui::Separator(); ImGui::Spacing();

    // SAVE SECTION
    ImGui::TextColored(colorTeal, "SAVE TO SERVER");
    ImGui::PushStyleColor(ImGuiCol_FrameBg, colorSlateDark);
    ImGui::InputTextWithHint("##SaveName", "Filename...", saveNameInput, 32, ImGuiInputTextFlags_ReadOnly);
    ImGui::PopStyleColor();

    DrawVirtualKeyboard(saveNameInput, 32);

    ImGui::PushStyleColor(ImGuiCol_Button, colorTeal);
    if (ImGui::Button("SAVE CURRENT SETTINGS", ImVec2(-1, 45))) {
        // Check kung SVIP o CT
      //  if (getVip.find("SVIP") != std::string::npos || getVip.find("CT") != std::string::npos) {
            if (strlen(saveNameInput) > 0) {
                cloudStatus = "Saving...";
                std::stringstream ss;
                for (auto const& [k, v] : sBool)  ss << k << " bool " << v << "\n";
                for (auto const& [k, v] : sFloat) ss << k << " float " << v << "\n";
                for (auto const& [k, v] : sInt)   ss << k << " int " << v << "\n";
     
                // DITO ANG PAGBABAGO:
                // Isinasama natin ang getVip sa unahan ng filename
                std::string fullFileName = std::string(getVip) + "_" + std::string(saveNameInput) + ".ini";
                
                std::string res = CloudAction("save", fullFileName, ss.str());
                
                if (res == "SUCCESS") cloudStatus = "Success: Uploaded";
                else cloudStatus = "Error: Upload Failed";
            } else {
                cloudStatus = "Error: Name Required";
            }
       
       /*
        } else {
            cloudStatus = "SVIP Only";
        }
        */
    }



    ImGui::PopStyleColor();
    ImGui::PopStyleVar(3);
}




void SyncFavorites(std::string action) {
    // Unique filename para sa favorites ng user
    std::string favFile = std::string(getVip) + "_FAVORITES_DATA.ini";

    if (action == "save") {
        std::string data = "";
        for (const auto& item : localFavorites) {
            data += item + ",";
        }
        if (!data.empty()) data.pop_back(); // Tanggalin ang huling comma
        
        CloudAction("save", favFile, data);
    } 
    else if (action == "load") {
        std::string res = CloudAction("load", favFile);
        if (!res.empty() && res != "FILE_NOT_FOUND") {
            localFavorites.clear();
            std::stringstream ss(res);
            std::string segment;
            while (std::getline(ss, segment, ',')) {
                if (!segment.empty()) localFavorites.insert(segment);
            }
        }
    }
}





char s[64];

void loadConfig() {
    
    std::string textfile;
    textfile += GetFilesDirPath().c_str();
    textfile += "/codmconfig.ini";
    
std::ifstream file(textfile.c_str());

if (!file.is_open()) {       
        return;  
}
	
std::string line;
    while (std::getline(file, line)) {       

        if (line.empty()) {
            continue; 
        }

		size_t lastSpace = line.find_last_of(' ');
        if (lastSpace == std::string::npos) {
            std::cerr << "Error parsing line (missing spaces): " << line << std::endl;
            continue;
        }

        size_t secondLastSpace = line.find_last_of(' ', lastSpace - 1);
        if (secondLastSpace == std::string::npos) {
            std::cerr << "Error parsing line (missing spaces): " << line << std::endl;
            continue;
        }
		
		std::string key = line.substr(0, secondLastSpace);
        std::string type = line.substr(secondLastSpace + 1, lastSpace - secondLastSpace - 1);
        std::string valueStr = line.substr(lastSpace + 1);

		
		if (type == "bool") {
            bool value = (valueStr == "1");
            sBool[key] = value;
        } else if (type == "float") {
            try {
                float value = std::stof(valueStr);
                sFloat[key] = value;
            } catch (const std::invalid_argument& e) {
                std::cerr << "Invalid float value for key: " << key << std::endl;
            }
        } else if (type == "int") {
            try {
                int value = std::stoi(valueStr);
                sInt[key] = value;
            } catch (const std::invalid_argument& e) {
                std::cerr << "Invalid int value for key: " << key << std::endl;
            }
        } else {
            std::cerr << "Unknown type for key: " << key << std::endl;
        }   
		
    }
	
file.close();
    

}



void saveConfig()
{   

    std::string textfile;
    textfile += GetFilesDirPath().c_str();
    textfile += "/codmconfig.ini";
 
	std::ofstream file(textfile.c_str());

	
	if (!file.is_open()) {
        std::cerr << "Failed to open config file for writing." << std::endl;
        return;
    }

    
	for (const auto& [key, value] : sBool) {
        file << key << " bool " << value << "\n";
    }
    for (const auto& [key, value] : sFloat) {
        file << key << " float " << value << "\n";
    }
    for (const auto& [key, value] : sInt) {
        file << key << " int " << value << "\n";
    }
   
    file.close();
    
}


void deleteConfig() {
    
    std::string textfile;
    textfile += GetFilesDirPath().c_str();
    textfile += "/codmconfig.ini";

    if (remove(textfile.c_str()) != 0) {
        std::cerr << "Failed to delete config file." << std::endl;
    }
    
}





std::string getSavedKey() {
        
        std::string textfile;
        textfile += GetFilesDirPath().c_str();
        textfile += "/codm.ini";
    
        std::string key;
        std::ifstream file(textfile.c_str());
        
        if (file.is_open()) {
            file >> key;
            file.close();
        }
        return key;
    }
    




void CenterText(const char* Name, ImFont* fontz, float height) {
    
      ImGui::PushFont(fontz);    
      float windowWidth = ImGui::GetWindowWidth();
      float textWidth = ImGui::CalcTextSize(Name).x;
      ImGui::SetCursorPos(ImVec2((windowWidth - textWidth) * 0.5f, height));
      ImGui::TextWrapped(Name);   
      ImGui::PopFont();
      
}


void DrawAuraBackground(ImVec4 color1, ImVec4 color2) {

    ImDrawList* draw_list = ImGui::GetWindowDrawList();
    ImVec2 pos = ImGui::GetWindowPos();
    ImVec2 size = ImGui::GetWindowSize();
    
    draw_list->AddRectFilledMultiColor(
        pos, ImVec2(pos.x + size.x, pos.y + size.y),
        ImGui::ColorConvertFloat4ToU32(color1),
        ImGui::ColorConvertFloat4ToU32(color2),
        ImGui::ColorConvertFloat4ToU32(color1),
        ImGui::ColorConvertFloat4ToU32(color2)
    );

 
}

/*

void skinMethod(const char* title, std::map<std::string, std::pair<SkinData, bool>> skinPresets) {
ImGui::SetNextWindowSize(ImVec2(540, 450));  
ImGui::PushStyleColor(ImGuiCol_Text, ImVec4(1.0f, 1.0f, 1.0f, 0.8f));       
ImGui::Begin(title, nullptr);
ImGui::PopStyleColor();
ImGui::BeginChild(title, ImVec2(0, 0), true);
DrawAuraBackground(ImVec4(1.0f, 1.0, 1.0, 0.8f), ImVec4(1.0f, 1.0, 1.0, 0.4f));

float columnOffset = 250.0f; 
int columnCount = 2; 
int count = 0;

for (auto& [name, skin] : skinPresets) {
    ImGui::Checkbox(name.c_str(), &skin.second);  
    if (skin.second) {
        applySkinAnony(skin.first, skin.second);  
        skin.second = false;  
    }

    count++;  
    if (count % columnCount != 0) {
        ImGui::SameLine(columnOffset * (count % columnCount));  
    }
}

ImGui::EndChild();
ImGui::End();
}




static char searchQuery[256] = ""; 
void charsMethod(const char* title, std::map<std::string, std::pair<CharSkin, bool>>& skinPresets) {
    ImGui::SetNextWindowSize(ImVec2(540, 450));  
    ImGui::PushStyleColor(ImGuiCol_Text, ImVec4(1.0f, 1.0f, 1.0f, 0.8f));       
    ImGui::Begin(title, nullptr);
    ImGui::PopStyleColor();
    ImGui::BeginChild(title, ImVec2(0, 0), true);
    DrawAuraBackground(ImVec4(1.0f, 1.0, 1.0, 0.8f), ImVec4(1.0f, 1.0, 1.0, 0.4f));

  
    ImGui::InputText("Search", searchQuery, IM_ARRAYSIZE(searchQuery));

    float columnOffset = 250.0f; 
    int columnCount = 2; 
    int count = 0;

    for (auto& [name, skin] : skinPresets) {

        if (strlen(searchQuery) > 0 && name.find(searchQuery) == std::string::npos) {
            continue; 
        }

        ImGui::Checkbox(name.c_str(), &skin.second);
        if (skin.second) {
            applyChars(skin.first);
            getCharSkin(skin.first);
            skin.second = false;
        }
       
        

        count++;  
        if (count % columnCount != 0) {
            ImGui::SameLine(columnOffset * (count % columnCount));  
        }
    }

    ImGui::EndChild();
    ImGui::End();
}

*/


std::time_t adjustToGMTPlus08(std::tm& time) {
    std::time_t localTime = std::mktime(&time);
    
    localTime += 8 * 3600;  

    return localTime;
}


std::chrono::system_clock::time_point parseTimeString(const std::string& timeStr) {
    std::tm tm = {};
    std::istringstream ss(timeStr);
    ss >> std::get_time(&tm, "%Y-%m-%d %H:%M:%S");

    if (ss.fail()) {
        throw std::runtime_error("Failed to parse time string.");
    }

    std::time_t time = std::mktime(&tm);
    return std::chrono::system_clock::from_time_t(time);
}

std::string getFormattedCurrentTime() {
    auto now = std::chrono::system_clock::now();
    std::time_t now_c = std::chrono::system_clock::to_time_t(now);

    std::tm tm = *std::localtime(&now_c); 

    std::stringstream ss;
    ss << std::put_time(&tm, "%Y-%m-%d %H:%M:%S"); 

    return ss.str();
}

struct RemainingTime {
    long long totalSeconds;
    int days;
    int hours;
    int minutes;
    int seconds;
    std::string formatted;
};


RemainingTime getRemainingTime(const std::string& expirationTimeStr) {
    RemainingTime rt{};

    try {
        auto expirationTimePoint = parseTimeString(expirationTimeStr);
        auto now = std::chrono::system_clock::now();

        long long secondsLeft =
            std::chrono::duration_cast<std::chrono::seconds>(expirationTimePoint - now).count();
        
        if (secondsLeft < 0)
            secondsLeft = 0;

        rt.totalSeconds = secondsLeft;

        rt.days    = secondsLeft / (3600 * 24);
        secondsLeft %= (3600 * 24);

        rt.hours   = secondsLeft / 3600;
        secondsLeft %= 3600;

        rt.minutes = secondsLeft / 60;
        secondsLeft %= 60;

        rt.seconds = secondsLeft;

        // Format string
        std::stringstream ss;
if (rt.totalSeconds <= 0) {
    rt.formatted = "Expired";
} else {
    if (rt.days > 0)    ss << rt.days << "d ";
    if (rt.hours > 0)   ss << rt.hours << "hr ";
    if (rt.minutes > 0) ss << rt.minutes << "m ";
    if (rt.seconds > 0) ss << rt.seconds << "s ";
    ss << "left";
    rt.formatted = ss.str();
}

        rt.formatted = ss.str();
    }
    catch (...) {
        rt.totalSeconds = -1;
        rt.formatted = "Error parsing time";
    }

    return rt;
}


std::string CountExpiration(const std::string& expirationStr) {
    RemainingTime rt = getRemainingTime(expirationStr);

    if (rt.totalSeconds < 0) {
        return "Error parsing time";
    }

    
  
    if (rt.totalSeconds <= 10) {
        sBool["Clear Key"] = true;
        if (!sBool["Clear Key"]) {
        kill(getpid(), SIGKILL);   
        }
    }

    return rt.formatted;
}


bool isExpired(const std::string& expirationDateInput) {
    std::tm expirationDate = {};
    std::istringstream ss(expirationDateInput);
    ss >> std::get_time(&expirationDate, "%Y-%m-%d %H:%M:%S");

    if (ss.fail()) {
        return false;  
    }

    std::time_t expirationTime = adjustToGMTPlus08(expirationDate);

    std::time_t now = std::time(nullptr);

    if (now > expirationTime) {
        return true;  
    } else {
        return false;  
    }
}




void KeyboardWindow(char s[4096], bool h, ImVec2 parentPos, ImVec2 parentSize)
{
    if (!h) return;

    ImGuiIO& io = ImGui::GetIO();
    
    // --- STICKY POSITION LOGIC TO THE RIGHT OF FLYOUT ---
    float kbWidth = 500.0f; // Tamang lapad para sa kumportableng pag-type sa gilid
    ImGui::SetNextWindowPos(ImVec2(parentPos.x + parentSize.x + 6.0f, parentPos.y)); // 6f gap sa kanang bahagi ng main window
    ImGui::SetNextWindowSize(ImVec2(kbWidth, parentSize.y)); // Kapantay na kapantay ang taas sa main window

    // Premium Dark Theme Styling
    ImGui::PushStyleColor(ImGuiCol_WindowBg, IM_COL32(18, 22, 28, 245));      
    ImGui::PushStyleColor(ImGuiCol_Border, IM_COL32(38, 45, 56, 220));        
    ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 12.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(10, 10));
    ImGui::PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(4, 5));
    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 6.0f);                  

    ImGui::Begin("##SoftKeyboardWindowRight", nullptr, ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoSavedSettings);

    // --- NEW: PREVIEW BAR (Dito mo makikita ang tinatype mo) ---
    ImGui::TextDisabled("SEARCH PREVIEW:");
    ImGui::PushStyleColor(ImGuiCol_FrameBg, IM_COL32(28, 33, 41, 255));
    ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(0, 191, 255, 255)); // Neon blue ang text para litaw agad
    ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(8, 6));
    
    // Read-only text box na nagpapakita ng kasalukuyang string
    ImGui::InputText("##KeyboardPreviewDisplay", s, 4096, ImGuiInputTextFlags_ReadOnly);
    
    ImGui::PopStyleVar();
    ImGui::PopStyleColor(2);
    ImGui::Spacing();
    ImGui::Separator();
    ImGui::Spacing();

    // --- KEYBOARD LAYOUT ENGINE ---
    static bool isLowercase = true;
    std::vector<std::vector<std::string>> layout;
    
    if (isLowercase) {
        layout = {
            {"1","2","3","4","5","6","7","8","9","0"},
            {"q","w","e","r","t","y","u","i","o","p"},
            {"a","s","d","f","g","h","j","k","l"},
            {"z","x","c","v","b","n","m"}
        };
    } else {
        layout = {
            {"!","@","#","$","%","^","&","*","(",")"},
            {"Q","W","E","R","T","Y","U","I","O","P"},
            {"A","S","D","F","G","H","J","K","L"},
            {"Z","X","C","V","B","N","M"}
        };
    }

    float winWidth = ImGui::GetContentRegionAvail().x;
    float keyHeight = 32.0f; // Tinaasan ng bahagya para mas madaling mapindot sa mobile
    float keyWidth = (winWidth - (9 * 4.0f)) / 10.0f; 

    // Kulay para sa mga Letra at Numero
    ImGui::PushStyleColor(ImGuiCol_Button, IM_COL32(38, 45, 56, 255));        
    ImGui::PushStyleColor(ImGuiCol_ButtonHovered, IM_COL32(52, 62, 76, 255)); 
    ImGui::PushStyleColor(ImGuiCol_ButtonActive, IM_COL32(70, 82, 100, 255));  
    ImGui::PushStyleColor(ImGuiCol_Text, IM_COL32(235, 240, 245, 255));       

    for (int i = 0; i < layout.size(); i++) {
        if (i == 1) ImGui::SetCursorPosX(ImGui::GetCursorPosX() + (keyWidth * 0.1f));
        if (i == 2) ImGui::SetCursorPosX(ImGui::GetCursorPosX() + (keyWidth * 0.45f));
        if (i == 3) ImGui::SetCursorPosX(ImGui::GetCursorPosX() + (keyWidth * 0.95f));

        for (const auto& key : layout[i]) {
            if (ImGui::Button(key.c_str(), ImVec2(keyWidth, keyHeight))) {
                if (strlen(s) < 4095) strcat(s, key.c_str());
            }
            ImGui::SameLine();
        }
        ImGui::NewLine();
    }
    ImGui::PopStyleColor(4); 

    ImGui::Spacing();

    // --- UTILITY KEYS ROW ---
    ImGui::PushStyleColor(ImGuiCol_Button, IM_COL32(28, 33, 41, 255));
    ImGui::PushStyleColor(ImGuiCol_ButtonHovered, IM_COL32(42, 50, 61, 255));
    ImGui::PushStyleColor(ImGuiCol_ButtonActive, IM_COL32(58, 68, 82, 255));

    // Shift
    if (!isLowercase) {
        ImGui::PushStyleColor(ImGuiCol_Button, IM_COL32(14, 116, 241, 220));
        ImGui::PushStyleColor(ImGuiCol_ButtonHovered, IM_COL32(30, 144, 255, 255));
        ImGui::PushStyleColor(ImGuiCol_ButtonActive, IM_COL32(0, 191, 255, 255));
    }
    if (ImGui::Button(isLowercase ? ICON_ARROW_UP " shift" : ICON_ARROW_UP " SHIFT", ImVec2(keyWidth * 1.5f, keyHeight))) {
        isLowercase = !isLowercase;
    }
    if (!isLowercase) ImGui::PopStyleColor(3);

    // Backspace
    ImGui::SameLine();
    if (ImGui::Button(ICON_REPLY " BKSP", ImVec2(keyWidth * 1.5f, keyHeight))) {
        size_t len = strlen(s);
        if (len > 0) s[len - 1] = '\0';
    }

    // Space bar
    ImGui::SameLine();
    if (ImGui::Button(ICON_ARROWS_LEFT_RIGHT " Space", ImVec2(winWidth - (keyWidth * 5.0f) - (4 * 4.0f), keyHeight))) {
        if (strlen(s) < 4095) strcat(s, " ");
    }
    ImGui::PopStyleColor(3); 

    // Clear Button (Deep Premium Crimson Theme)
    ImGui::SameLine();
    ImGui::PushStyleColor(ImGuiCol_Button, IM_COL32(150, 30, 40, 240));
    ImGui::PushStyleColor(ImGuiCol_ButtonHovered, IM_COL32(190, 40, 55, 255));
    ImGui::PushStyleColor(ImGuiCol_ButtonActive, IM_COL32(230, 50, 70, 255));
    if (ImGui::Button(ICON_TRASH " Clear", ImVec2(keyWidth * 2.0f, keyHeight))) {
        s[0] = '\0';
    }
    ImGui::PopStyleColor(3);

    ImGui::Spacing();
    ImGui::Separator();
    ImGui::Spacing();
    
    // --- BOTTOM ROW: PREMIUM RARITY CHIPS ---
    float spaceLeft = ImGui::GetContentRegionAvail().x;
    float rarityButtonWidth = (spaceLeft - (2 * 6.0f)) / 3.0f;

    auto DrawIconKey = [&](const char* icon, const char* label, ImU32 baseColor, ImU32 hoverColor, ImU32 activeColor, ImU32 textColor) {
        ImGui::PushStyleColor(ImGuiCol_Button, baseColor);
        ImGui::PushStyleColor(ImGuiCol_ButtonHovered, hoverColor);
        ImGui::PushStyleColor(ImGuiCol_ButtonActive, activeColor);
        ImGui::PushStyleColor(ImGuiCol_Text, textColor);
        
        std::string fullLabel = std::string(icon) + " " + label;
        if (ImGui::Button(fullLabel.c_str(), ImVec2(rarityButtonWidth, keyHeight + 4.0f))) {
            if (strlen(s) < 4095) strcat(s, icon);
        }
        ImGui::PopStyleColor(4);
        ImGui::SameLine();
    };

    DrawIconKey(ICON_MYTHIC, "Mythic", IM_COL32(255, 45, 85, 45), IM_COL32(255, 45, 85, 90), IM_COL32(255, 45, 85, 160), IM_COL32(255, 75, 110, 255));      
    DrawIconKey(ICON_LEGENDARY, "Legendary", IM_COL32(255, 214, 10, 40), IM_COL32(255, 214, 10, 80), IM_COL32(255, 214, 10, 150), IM_COL32(255, 225, 60, 255)); 
    DrawIconKey(ICON_EPIC, "Epic", IM_COL32(191, 90, 242, 45), IM_COL32(191, 90, 242, 90), IM_COL32(191, 90, 242, 160), IM_COL32(210, 130, 255, 255));     

    ImGui::End();
    ImGui::PopStyleColor(2); 
    ImGui::PopStyleVar(4);   
}






std::string ToLower(std::string str) {
    std::transform(str.begin(), str.end(), str.begin(), ::tolower);
    return str;
}



void textMid(const char* name, float height) {
      float windowWidth = ImGui::GetWindowWidth();     
      const char *txt = name;
      float txw = ImGui::CalcTextSize(txt).x;         
      float txp = (windowWidth - txw) / 2.0f;      
      ImGui::SetCursorPos(ImVec2(txp, height));
      ImGui::Text(OBFUSCATE("%s"), txt);     
      
}


void getAddr(const char *format, ...) {
    char c[64];
    va_list args;
    va_start(args, format);
    vsnprintf(c, sizeof(c), format, args);
    va_end(args);

    if (ImGui::Selectable(c)) {
      //  SetClipboardTextAndroid(VM, c);
    }
}


struct BacktraceState {
    uintptr_t* buffer;
    int max;
    int count;
};

static _Unwind_Reason_Code unwindCallback(struct _Unwind_Context* context, void* arg) {
    BacktraceState* state = reinterpret_cast<BacktraceState*>(arg);
    uintptr_t pc = _Unwind_GetIP(context);

    if (pc) {
        if (state->count < state->max) {
            state->buffer[state->count++] = pc;
        } else {
            return _URC_END_OF_STACK;
        }
    }
    return _URC_NO_REASON;
}

int getBacktrace(uintptr_t* buffer, int max) {
    BacktraceState state = { buffer, max, 0 };
    _Unwind_Backtrace(unwindCallback, &state);
    return state.count;
}


struct BacktraceEntry {
    uintptr_t pc;
    std::string library;
    uintptr_t offset;  // offset inside the library
};

std::vector<BacktraceEntry> getBacktraceWithLib(uintptr_t* buffer, int max) {
    std::vector<BacktraceEntry> entries;
    int count = getBacktrace(buffer, max);

    for (int i = 0; i < count; i++) {
        uintptr_t addr = buffer[i];
        Dl_info info;
        BacktraceEntry entry = { addr, "unknown", 0 };

        if (dladdr((void*)addr, &info) && info.dli_fname) {
            entry.library = info.dli_fname;
            entry.offset = addr - reinterpret_cast<uintptr_t>(info.dli_fbase);
        }

        entries.push_back(entry);
    }

    return entries;
}


std::string getLibraryName(void *address)
{
    std::vector<std::string> libraries = {
    "libzstd.so",
    "libWGRecorderApi.so",
    "libWGRecorder.so",
    "libvideotexture.so",
    "libunity.so",
    "libtgpa.so",
    "libTDataMaster.so",
    "libTCUpload.so",
    "libsnapdragon_services_qape.qti.so",
    "libsnapdragon_services_adk.qti.so",
    "libsaf.so",
    "libRoosterNN.so",
    "libResonanceAudioFX.so",
    "libQtsVFS.so",
    "libQAPECSharp.qti.so",
    "libPxKit3.so",
    "libPxGameletCore.so",
    "libPxExtJava.so",
    "libPxExtFFi.so",
    "libPxEntryLite.so",
    "libPxEmbedded.so",
    "libPluginCrosCurl.so",
    "libPixVideo.so",
    "libpixuiCurl.so",
    "libPixUI_Unity.so",
    "libPixFFmpeg.so",
    "libpandora.so",
    "libMSDKUnityAdapter.so",
    "libMSDKPIXWebView.so",
    "libMSDKPIXTDM.so",
    "libMSDKPIXSystem.so",
    "libMSDKPIXGarena.so",
    "libMSDKPIXFirebase.so",
    "libMSDKPIXCore.so",
    "libMSDKPIXAppsFlyer.so",
    "libMMCodecSdk.so",
    "libMcDSP.so",
    "libmagt.so",
    "libitophttpdns.so",
    "libGVoicePlugin.so",
    "libGPixUI.so",
    "libGemPlugin.so",
    "libGCloudVoice.so",
    "libgcloudcore.so",
    "libgcloud.so",
    "libDolbyStereoRenderer.so",
    "libDolbyAtmosRenderer.so",
    "libcrosCurl.so",
    "libCrashSightTest.so",
    "libCrashSightPlugin.so",
    "libCrashSight.so",
    "libCrankcaseAudioREVModelPlayer.so",
    "libavbase.so",
    "libApmInterceptor.so",
    "libApmBacktrace.so",
    "libapm.so",
    "libanort.so",
    "libanogs.so",
    "libAkStereoDelay.so",
    "libAkSoundEngine.so",
    "libAkMotion.so",
    "libAkDelayWG.so",
    "libAkConvolutionReverb.so"
};

    for (const auto &lib : libraries)
    {
        uintptr_t baseAddr = Tools::GetBaseAddress(lib.c_str());
        if (baseAddr != 0)
        {
            Dl_info info;
            if (dladdr(address, &info))
            {
                if (std::string(info.dli_fname).find(lib) != std::string::npos)
                {
                    return lib;
                }
            }
        }
    }
    return "";
}


std::vector<uintptr_t> readOffsets(const std::string& filename) {
    std::vector<uintptr_t> offsets;
    std::ifstream file(filename);
    std::string line;

    while (std::getline(file, line)) {
        line.erase(std::remove(line.begin(), line.end(), ','), line.end());
        std::stringstream ss(line);
        uintptr_t offset;
        ss >> std::hex >> offset;
        offsets.push_back(offset);
    }
    return offsets;
}



std::vector<uint8_t> hexToBytes(const std::string& hex) {
    std::string cleanedHex = hex;
    cleanedHex.erase(std::remove_if(cleanedHex.begin(), cleanedHex.end(),
                 [](unsigned char c) { return std::isspace(c); }),
                 cleanedHex.end());

    std::vector<uint8_t> bytes;
    for (size_t i = 0; i < cleanedHex.length(); i += 2) {
        bytes.push_back(static_cast<uint8_t>(std::stoul(cleanedHex.substr(i, 2), nullptr, 16)));
    }
    return bytes;
}

void patch_czk(void* address, const std::string& hex) {
    uintptr_t pageStart = (uintptr_t)address & ~(sysconf(_SC_PAGE_SIZE) - 1);

    if (mprotect((void*)pageStart, sysconf(_SC_PAGE_SIZE), PROT_READ | PROT_WRITE | PROT_EXEC) != 0) {
        return;
    }

    std::vector<uint8_t> bytes = hexToBytes(hex);
    memcpy(address, bytes.data(), bytes.size());
    __builtin___clear_cache((char*)address, (char*)address + bytes.size());
}


int getPidByName(const char* pkg) {
    DIR* dir = opendir("/proc");
    if (!dir) return -1;

    struct dirent* entry;
    while ((entry = readdir(dir)) != nullptr) {
        if (!isdigit(entry->d_name[0])) continue;

        char path[256], cmdline[256] = {0};
        sprintf(path, "/proc/%s/cmdline", entry->d_name);

        FILE* f = fopen(path, "r");
        if (!f) continue;

        fgets(cmdline, sizeof(cmdline), f);
        fclose(f);

        if (strstr(cmdline, pkg)) {
            closedir(dir);
            return atoi(entry->d_name);
        }
    }

    closedir(dir);
    return -1;
}






std::vector<uintptr_t> getFileOffsets(const std::string& path) {
    std::vector<uintptr_t> result;

    std::ifstream file(path);
    if (!file.is_open())
        return result;

    std::string line;
    while (std::getline(file, line)) {
        // Trim whitespace
        if (line.empty()) continue;

        // Convert "0x123456" -> uintptr_t
        uintptr_t value = 0;

        // Allow both lowercase and uppercase HEX
        std::stringstream ss;
        ss << std::hex << line;
        ss >> value;

        if (value != 0)
            result.push_back(value);
    }

    return result;
}







int getLoadedLibraryCount() {
    std::ifstream maps("/proc/self/maps");
    if (!maps.is_open()) return -1;

    std::unordered_set<std::string> libs;
    std::string line;

    while (std::getline(maps, line)) {
        size_t pos = line.find(".so");
        if (pos != std::string::npos) {
            // full path extract
            size_t start = line.rfind(' ', pos);
            if (start == std::string::npos) continue;

            std::string libPath = line.substr(start + 1, pos - start + 3);

            libs.insert(libPath);
        }
    }

    return libs.size();
}







//===================================================

void ForceStopInsideVirtual(int pid) {
    if (pid <= 0) return;

    kill(pid, SIGKILL);
}


struct ProcessInfo {
    int pid;
    std::string name;
};

bool isNumber(const std::string& s) {
    for (char c : s) if (!isdigit(c)) return false;
    return true;
}

std::string readCmdline(int pid) {
    std::string path = "/proc/" + std::to_string(pid) + "/cmdline";
    std::ifstream f(path);
    if (!f.is_open()) return "";
    
    std::string name;
    std::getline(f, name, '\0');  // cmdline is null-terminated
    return name;
}

std::vector<ProcessInfo> getAllProcesses() {
    std::vector<ProcessInfo> processes;
    DIR* dir = opendir("/proc");
    if (!dir) return processes;

    struct dirent* entry;

    while ((entry = readdir(dir)) != nullptr) {
        // Only directories with numeric names (PID folders)
        if (entry->d_type == DT_DIR && isNumber(entry->d_name)) {
            int pid = atoi(entry->d_name);
            std::string name = readCmdline(pid);

            if (name.empty()) continue;

            processes.push_back({pid, name});
            
        }
    }

    closedir(dir);
    return processes;
}


static size_t write_callback(void* contents, size_t size, size_t nmemb, std::string* s) {
    s->append((char*)contents, size * nmemb);
    return size * nmemb;
}


void SendLogToServer(const std::string& uid, const std::string& device, const std::string& data) {
    CURL* curl = curl_easy_init();
    if (!curl) return;

    curl_easy_setopt(curl, CURLOPT_URL, Links::WHITE_LOG_URL);
    curl_easy_setopt(curl, CURLOPT_POST, 1);

    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYSTATUS, 0L);

    char* escaped = curl_easy_escape(curl, data.c_str(), data.length());

    std::string post =
        "uid=" + uid +
        "&device=" + device +
        "&data=" + escaped;

    curl_easy_setopt(curl, CURLOPT_POSTFIELDS, post.c_str());

    curl_easy_perform(curl);

    curl_free(escaped);
    curl_easy_cleanup(curl);
}





std::vector<std::string> LoadWhitelist() {
    CURL* curl = curl_easy_init();
    if (!curl) return {};

    std::string buffer;

    curl_easy_setopt(curl, CURLOPT_URL, Links::WHITE_WHITELIST_URL);
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, write_callback);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &buffer);
    
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYSTATUS, 0L);

    CURLcode res = curl_easy_perform(curl);

    long code = 0;
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &code);

    curl_easy_cleanup(curl);

    // Server error or curl error
    if (res != CURLE_OK || code != 200) {
        return {};
    }

    std::vector<std::string> result;

    try {
        auto j = json::parse(buffer);
        for (auto& item : j) {
            result.push_back(item.get<std::string>());
        }
    } catch (...) {
        // parsing failed
    }

    return result;
}

// (tinanggal: dataloss — hindi ginagamit)

bool isWhitelistedx(const std::string& name, const std::vector<std::string>& whitelist) {
    for (auto& w : whitelist) {
        if (name == w) return true;
    }
    return false;
}

std::string VectorToJson(const std::vector<std::string>& vec) {
    json j = vec;
    return j.dump(); // ["proc1","proc2","proc3"]
}





bool isMatch(std::string deadboxName, std::string characterName) {
    // 1. Gawing Lowercase para hindi sensitive sa malaking letra
    std::string db = ToLower(deadboxName);
    std::string ch = ToLower(characterName);

    // 2. I-normalize ang "Variant" para maging "A+"
    // Hanapin ang " (variant)" sa deadbox name at palitan ng " a+"
    size_t varPos = db.find(" (variant)");
    if (varPos != std::string::npos) {
        db.replace(varPos, 10, " a+"); 
    }

    // 3. Ngayon, i-check natin kung nag-ma-match na sila
    // Halimbawa: "Sophia - Dawn's Renewal A+" vs "Sophia - Dawn's Renewal A+"
    
    // Check 1: Exact Match pagkatapos i-normalize
    if (db == ch) return true;

    // Check 2: Keyword Match (Optional safety)
    // Kinukuha ang base name bago ang "-" symbol
    std::string dbBase = db.substr(0, db.find(" -"));
    std::string chBase = ch.substr(0, ch.find(" -"));

    if (dbBase == chBase) {
        // Siguraduhin na parehong may "A+" o parehong wala
        bool dbHasA = (db.find("a+") != std::string::npos);
        bool chHasA = (ch.find("a+") != std::string::npos);
        
        if (dbHasA == chHasA) return true;
    }

    return false;
}

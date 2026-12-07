// Headless Mesen2 runner: mesenh <home> <rom> <script.lua> [timeout_s]
// Same as Mesen's --testrunner, without the .NET UI; the script may use io/os
// (os.getenv for settings) and ends the run with emu.exit(code).
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <fstream>
#include <sstream>
#include <thread>
#include <chrono>
#include "Core/Shared/SettingTypes.h"

extern "C" {
void InitDll();
void InitializeEmu(const char*, void*, void*, bool, bool, bool, bool);
bool LoadRom(char*, char*);
void Pause();
void Resume();
bool IsRunning();
int32_t GetStopCode();
void Stop();
void Release();
void SetEmulationFlag(EmulationFlags, bool);
void SetDebugConfig(DebugConfig);
void SetSnesConfig(SnesConfig);
void SetGbaConfig(GbaConfig);
int32_t LoadScript(char*, char*, char*, int32_t);
void GetLog(char*, uint32_t);
}

int main(int argc, char** argv) {
	if(argc < 4) { fprintf(stderr, "usage: mesenh <home> <rom> <script.lua> [timeout_s]\n"); return 2; }
	int timeout = argc > 4 ? atoi(argv[4]) : 600;
	std::ifstream f(argv[3]); std::stringstream ss; ss << f.rdbuf();
	std::string script = ss.str(), path = argv[3];
	std::string dir = path.substr(0, path.find_last_of('/') == std::string::npos ? 0 : path.find_last_of('/'));
	if(dir.empty()) dir = ".";

	InitDll();
	InitializeEmu(argv[1], nullptr, nullptr, true, true, true, true);
	Pause();
	SetEmulationFlag(EmulationFlags::ConsoleMode, true);
	DebugConfig dc = {};
	dc = DebugConfig();
	dc.ScriptAllowIoOsAccess = true;
	dc.ScriptTimeout = 100;
	SetDebugConfig(dc);
	// deterministic runs: power on with zeroed RAM (Mesen's default is random)
	SnesConfig sc = SnesConfig();
	sc.RamPowerOnState = RamState::AllZeros;
	sc.DisableFrameSkipping = true;               // screenshots of the exact frame
	sc.Port1.Type = ControllerType::SnesController; // emu.setInput needs a pad
	SetSnesConfig(sc);
	GbaConfig gc = GbaConfig();
	gc.RamPowerOnState = RamState::AllZeros;
	gc.DisableFrameSkipping = true;
	gc.SkipBootScreen = true;
	gc.Controller.Type = ControllerType::GbaController;
	SetGbaConfig(gc);
	if(!LoadRom(argv[2], (char*)"")) { fprintf(stderr, "cannot load %s\n", argv[2]); return 2; }
	if(LoadScript((char*)path.c_str(), (char*)dir.c_str(), (char*)script.c_str(), -1) < 0) {
		fprintf(stderr, "cannot load script\n"); return 2;
	}
	SetEmulationFlag(EmulationFlags::MaximumSpeed, true);
	Resume();
	int result = -1;
	auto t0 = std::chrono::steady_clock::now();
	while(std::chrono::steady_clock::now() - t0 < std::chrono::seconds(timeout)) {
		std::this_thread::sleep_for(std::chrono::milliseconds(50));
		if(!IsRunning()) { result = GetStopCode(); break; }
	}
	if(getenv("MESENH_LOG")) {
		static char buf[1 << 20]; GetLog(buf, sizeof buf); fputs(buf, stderr);
	}
	Stop();
	Release();
	return result;
}

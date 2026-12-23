--!strict
local MapRegistry = {}

export type LightingPreset = {
	ClockTime: number,
	Brightness: number,
	GeographicLatitude: number,
	OutdoorAmbient: Color3,
	Ambient: Color3,
	ColorShift_Top: Color3,
	AtmosphereDensity: number,
	AtmosphereColor: Color3,
	AtmosphereDecay: Color3,
	SunRaysIntensity: number,
}

export type MapInfo = {
	id: string,
	name: string,
	subtitle: string,
	accentColor: Color3,
	hazard: string?,
	lighting: LightingPreset,
}

MapRegistry.Maps = {
	{
		id = "ThaiTempleYard",
		name = "ลานดินวัดไทย",
		subtitle = "หมาวัดนอนขวางสนาม • แดดบ่ายหลังเลิกเรียน",
		accentColor = Color3.fromRGB(224, 128, 52),
		hazard = "TempleDog",
		lighting = {
			ClockTime = 16.35,
			Brightness = 2.65,
			GeographicLatitude = 14.5,
			OutdoorAmbient = Color3.fromRGB(138, 120, 100),
			Ambient = Color3.fromRGB(76, 64, 54),
			ColorShift_Top = Color3.fromRGB(255, 222, 174),
			AtmosphereDensity = 0.25,
			AtmosphereColor = Color3.fromRGB(244, 214, 174),
			AtmosphereDecay = Color3.fromRGB(190, 138, 94),
			SunRaysIntensity = 0.14,
		},
	},
	{
		id = "ClassicTempleMVP",
		name = "ลานดินคลาสสิก (MVP)",
		subtitle = "ประตูมิติ 4 มุม • วาร์ปสุ่มข้ามมุม!",
		accentColor = Color3.fromRGB(132, 92, 224),
		hazard = "CornerPortals",
		lighting = {
			ClockTime = 14.5,
			Brightness = 2.4,
			GeographicLatitude = 14.0,
			OutdoorAmbient = Color3.fromRGB(136, 136, 136),
			Ambient = Color3.fromRGB(70, 70, 70),
			ColorShift_Top = Color3.fromRGB(255, 248, 232),
			AtmosphereDensity = 0.20,
			AtmosphereColor = Color3.fromRGB(220, 228, 240),
			AtmosphereDecay = Color3.fromRGB(160, 172, 190),
			SunRaysIntensity = 0.08,
		},
	},
} :: { MapInfo }

function MapRegistry.GetDefaultId(): string
	return MapRegistry.Maps[1].id
end

function MapRegistry.GetById(id: string): MapInfo?
	for _, info in MapRegistry.Maps do
		if info.id == id then
			return info
		end
	end
	return nil
end

function MapRegistry.GetAll(): { MapInfo }
	return MapRegistry.Maps
end

function MapRegistry.GetClientList()
	local list = {}
	for _, info in MapRegistry.Maps do
		table.insert(list, {
			id = info.id,
			name = info.name,
			subtitle = info.subtitle,
			accentColor = { info.accentColor.R, info.accentColor.G, info.accentColor.B },
			hazard = info.hazard or "",
		})
	end
	return list
end

return MapRegistry

--!nonstrict
-- İskelet Korsan (Skeleton Pirate L1) modelini parçalardan kurar.
-- Model kütüphanesindeki (ModelLibrary/9_Enemies/SkeletonPirate_L1) R6 iskeletin birebir kopyası:
-- yeşil parlayan gözlü kafatası, üç köşeli şapka, yırtık kırmızı yelek, şort, tek bot, paslı pala.
-- Veri kütüphane modelinden okunup buraya yazıldı (her parça: bağlı olduğu uzva göre konum).
--
-- ReplicatedStorage.Assets.Enemies.SkeletonPirate_L1 varsa (şu an: kemikli Cursed Corsair) onu klonlar;
-- yoksa aşağıdaki parça iskelet çizilir. Şablonda "SwordId" attribute'u varsa o kılıç sağ ele verilir
-- (HumanoidRootPart.SwordGrip Motor6D; eli client/Combat/SkinnedRig takip eder).
--
-- Kullanım (server):
--   local skel = SkeletonModelBuilder.Build()   -- Model (unanchored), PrimaryPart = HumanoidRootPart
--   skel:PivotTo(cf); skel.Parent = workspace
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SwordModelBuilder = require(script.Parent:WaitForChild("SwordModelBuilder"))

local SkeletonModelBuilder = {}

local BONE = { 214, 203, 170 }

-- R6 gövde parçaları (görünmez; görünen her şey üstlerine kaynaklı detay parçaları)
local BODY = {
	{ "HumanoidRootPart", { 2, 2, 1 }, CFrame.new(0, 0, 0) },
	{ "Torso", { 2, 2, 1 }, CFrame.new(0, 0, 0) },
	{ "Head", { 2, 1, 1 }, CFrame.new(0, 1.5, 0) },
	{ "Left Arm", { 1, 2, 1 }, CFrame.new(-1.5, 0, 0) },
	{ "Right Arm", { 1, 2, 1 }, CFrame.new(1.5, 0, 0) },
	{ "Left Leg", { 1, 2, 1 }, CFrame.new(-0.5, -2, 0) },
	{ "Right Leg", { 1, 2, 1 }, CFrame.new(0.5, -2, 0) },
}

-- Standart R6 eklemleri: { ad, Part0, Part1, C0, C1 }
local function cfc(t)
	return CFrame.new(table.unpack(t))
end
local MOTORS = {
	{ "RootJoint", "HumanoidRootPart", "Torso", { 0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0 }, { 0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0 } },
	{ "Left Hip", "Torso", "Left Leg", { -1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0 }, { -0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0 } },
	{ "Left Shoulder", "Torso", "Left Arm", { -1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0 }, { 0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0 } },
	{ "Right Hip", "Torso", "Right Leg", { 1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0 }, { 0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0 } },
	{ "Right Shoulder", "Torso", "Right Arm", { 1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0 }, { -0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0 } },
	{ "Neck", "Torso", "Head", { 0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0 }, { 0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0 } },
}

-- Detay parçaları: { ad, sınıf, bağlı uzuv, boyut, uzva göre CFrame, renk, malzeme, seçenekler }
-- seçenekler: shape, mesh = {tip, ölçek, kayma, id}, light = {parlaklık, menzil, renk}, grp = "Cutlass" (palanın modeli)
-- stylua: ignore start
local PARTS = {
{'NeckVertebra','Part','Torso',{0.1,0.26,0.26},{0,1.15,0.12,-0,-1,0,1,-0,0,0,0,1},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'NeckVertebra','Part','Torso',{0.12,0.3,0.3},{0,1,0.12,-0,-1,0,1,-0,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Vertebra','Part','Torso',{0.1,0.32,0.32},{0,-0.22,0.15,-0,-1,0,1,-0,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Vertebra','Part','Torso',{0.1,0.32,0.32},{0,-0.42,0.15,-0,-1,0,1,-0,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.559,0.09,0.09},{-0.52,-0.085,-0.205,0.6099,0.1057,0.7854,-0.1708,0.9853,-0,-0.7739,-0.1341,0.619},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.647,0.09,0.09},{-0.39,-0.015,0.1,-0.9431,-0.0771,0.3235,-0.0815,0.9967,-0,-0.3224,-0.0264,-0.9462},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.559,0.09,0.09},{0.52,-0.085,-0.205,-0.6065,-0.1055,0.788,-0.1713,0.9852,-0,-0.7764,-0.135,-0.6157},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Sternum','Part','Torso',{0.2,0.75,0.1},{0,0.4,-0.42,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'Belt','Part','Torso',{1.4,0.2,0.82},{0,-0.62,0.02,1,0,0,0,1,0,0,0,1},{58,40,26},'Leather',shape='Block'},
{'Clavicle','Part','Torso',{0.982,0.13,0.13},{-0.56,0.935,-0.16,-0.9384,0.0301,-0.3443,0.032,0.9995,0,0.3441,-0.011,-0.9389},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Buckle','Part','Torso',{0.34,0.28,0.06},{0,-0.62,-0.44,1,0,0,0,1,0,0,0,1},{140,102,48},'CorrodedMetal',shape='Block'},
{'Clavicle','Part','Torso',{0.982,0.13,0.13},{0.56,0.935,-0.16,0.9387,-0.03,-0.3433,0.032,0.9995,0,0.3432,-0.011,0.9392},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'VestTatter','Part','Torso',{0.07,0.45,0.22},{-0.88,-0.575,-0.15,0.9962,0.0872,0,-0.0872,0.9962,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'Rib','Part','Torso',{0.647,0.09,0.09},{0.39,-0.015,0.1,0.9436,0.0768,0.3221,-0.0811,0.9967,-0,-0.321,-0.0261,0.9467},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Pelvis','Part','Torso',{1.35,0.55,0.75},{0,-0.8,0.02,1,0,0,0,1,0,0,0,1},{186,180,140},'Limestone',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'VestTatter','Part','Torso',{0.07,0.3,0.22},{0.88,-0.5,0.1,0.9976,-0.0698,0,0.0698,0.9976,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'Rib','Part','Torso',{0.789,0.09,0.09},{-0.445,0.185,-0.205,0.8341,0.0999,0.5425,-0.1189,0.9929,-0,-0.5387,-0.0645,0.84},{122,138,86},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.789,0.09,0.09},{0.445,0.185,-0.205,-0.8329,-0.1,0.5442,-0.1193,0.9929,-0,-0.5404,-0.0649,-0.8389},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.756,0.09,0.09},{-0.425,0.455,-0.205,0.8169,0.1023,0.5677,-0.1243,0.9922,-0,-0.5633,-0.0706,0.8233},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.723,0.09,0.09},{0.43,0.255,0.1,0.9556,0.0692,0.2865,-0.0722,0.9974,-0,-0.2858,-0.0207,0.9581},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.723,0.09,0.09},{-0.43,0.255,0.1,-0.9552,-0.0695,0.2876,-0.0725,0.9974,-0,-0.2869,-0.0209,-0.9577},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'VestFrontL','Part','Torso',{0.38,1.3,0.07},{-0.72,0.27,-0.37,0.9272,0,-0.3746,0,1,0,0.3746,0,0.9272},{104,44,40},'Fabric',shape='Block'},
{'VestFrontR','Part','Torso',{0.38,1.3,0.07},{0.72,0.27,-0.37,0.9272,0,0.3746,0,1,0,-0.3746,0,0.9272},{104,44,40},'Fabric',shape='Block'},
{'VestSideR','Part','Torso',{0.07,1.35,0.74},{0.88,0.25,0.03,1,0,0,0,1,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'VestStrapR','Part','Torso',{0.4,0.08,0.84},{0.7,0.95,0.02,1,0,0,0,1,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'Rib','Part','Torso',{0.662,0.09,0.09},{-0.365,0.725,-0.205,0.7485,0.1081,0.6542,-0.1429,0.9897,-0,-0.6475,-0.0935,0.7563},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.572,0.09,0.09},{-0.35,0.795,0.1,-0.9255,-0.0863,0.3688,-0.0928,0.9957,-0,-0.3672,-0.0342,-0.9295},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.662,0.09,0.09},{0.365,0.725,-0.205,-0.7466,-0.1082,0.6565,-0.1434,0.9897,-0,-0.6497,-0.0941,-0.7543},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.572,0.09,0.09},{0.35,0.795,0.1,0.9263,0.0859,0.367,-0.0924,0.9957,-0,-0.3654,-0.0339,0.9302},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'VestTatter','Part','Torso',{0.2,0.42,0.07},{-0.7,-0.56,-0.37,0.9848,0.1736,0,-0.1736,0.9848,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'VestTatter','Part','Torso',{0.2,0.32,0.07},{0.74,-0.51,-0.37,0.9903,-0.1392,0,0.1392,0.9903,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'Spine','Part','Torso',{1.82,0.2,0.2},{0,0.125,0.15,0.0008,-0.5369,-0.8437,1,0.0015,0,0.0013,-0.8437,0.5369},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Rib','Part','Torso',{0.685,0.09,0.09},{-0.41,0.525,0.1,-0.9497,-0.0731,0.3046,-0.0768,0.997,-0,-0.3037,-0.0234,-0.9525},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'VestSideL','Part','Torso',{0.07,1.35,0.74},{-0.88,0.25,0.03,1,0,0,0,1,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'Rib','Part','Torso',{0.756,0.09,0.09},{0.425,0.455,-0.205,-0.8156,-0.1025,0.5695,-0.1247,0.9922,-0,-0.5651,-0.071,-0.822},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'VestBack','Part','Torso',{1.75,1.4,0.07},{0,0.25,0.42,1,0,0,0,1,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'VestStrapL','Part','Torso',{0.4,0.08,0.84},{-0.7,0.95,0.02,1,0,0,0,1,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'Rib','Part','Torso',{0.685,0.09,0.09},{0.41,0.525,0.1,0.9501,0.0728,0.3033,-0.0764,0.9971,-0,-0.3024,-0.0232,0.9529},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'VestTatter','Part','Torso',{0.2,0.28,0.07},{0.45,-0.49,0.42,0.9903,0.1392,0,-0.1392,0.9903,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'VestTatter','Part','Torso',{0.2,0.4,0.07},{-0.4,-0.55,0.42,0.9945,-0.1045,0,0.1045,0.9945,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'Shorts','Part','Left Leg',{0.68,0.75,0.62},{-0.02,0.78,0,0.9986,0.0523,0,-0.0523,0.9986,0,0,0,1},{96,80,62},'Fabric',shape='Block'},
{'Knee','Part','Left Leg',{0.3,0.3,0.3},{0,-0.08,-0.04,1,0,0,0,1,0,0,0,1},{194,182,146},'SmoothPlastic',shape='Ball'},
{'Femur','Part','Left Leg',{0.97,0.2,0.2},{0,0.4,0,0.0016,0.5369,-0.8437,-1,0.0029,-0,0.0024,0.8437,0.5369},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Fibula','Part','Left Leg',{0.688,0.08,0.08},{-0.09,-0.45,0.05,0.0324,0.9942,-0.1023,-0.9995,0.0326,-0,0.0033,0.1022,0.9948},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Tibia','Part','Left Leg',{0.773,0.15,0.15},{0,-0.44,0.01,0.0019,0.0629,-0.998,-0.9995,0.0309,-0,0.0308,0.9975,0.0629},{122,138,86},'SmoothPlastic',shape='Cylinder'},
{'PantsTatter','Part','Left Leg',{0.24,0.22,0.6},{-0.18,0.34,0,0.9903,0.1392,0,-0.1392,0.9903,0,0,0,1},{96,80,62},'Fabric',shape='Block'},
{'PantsTatter','Part','Left Leg',{0.24,0.36,0.6},{0.17,0.27,0,0.9945,-0.1045,0,0.1045,0.9945,0,0,0,1},{96,80,62},'Fabric',shape='Block'},
{'Foot','Part','Left Leg',{0.34,0.17,0.62},{0,-0.91,-0.16,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'Ankle','Part','Left Leg',{0.2,0.2,0.2},{0,-0.82,0.02,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Ball'},
{'Toes','Part','Left Leg',{0.3,0.08,0.16},{0,-0.95,-0.5,1,0,0,0,1,0,0,0,1},{194,182,146},'SmoothPlastic',shape='Block'},
{'Elbow','Part','Left Arm',{0.27,0.27,0.27},{0.15,-0.05,0.02,1,0,0,0,1,0,0,0,1},{194,182,146},'SmoothPlastic',shape='Ball'},
{'ShoulderBall','Part','Left Arm',{0.4,0.4,0.4},{0.3,0.72,0,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Ball'},
{'Ulna','Part','Left Arm',{0.793,0.08,0.08},{0.075,-0.425,0.048,-0.1943,-0.9797,-0.0484,-0.9809,0.1946,-0,0.0094,0.0475,-0.9988},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Radius','Part','Left Arm',{0.8,0.1,0.1},{0.075,-0.425,-0.042,-0.1943,-0.9797,-0.0484,-0.9809,0.1946,-0,0.0094,0.0475,-0.9988},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Palm','Part','Left Arm',{0.12,0.26,0.28},{0,-0.92,0,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'Finger','Part','Left Arm',{0.306,0.055,0.055},{0.025,-1.18,-0.12,0.179,0.7855,0.5925,-0.975,0.2222,-0,-0.1316,-0.5776,0.8056},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Finger','Part','Left Arm',{0.306,0.055,0.055},{0.025,-1.18,-0.02,0.179,0.7855,0.5925,-0.975,0.2222,-0,-0.1316,-0.5776,0.8056},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Finger','Part','Left Arm',{0.306,0.055,0.055},{0.025,-1.18,0.08,0.179,0.7855,0.5925,-0.975,0.2222,-0,-0.1316,-0.5776,0.8056},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'ArmRagTail','Part','Left Arm',{0.08,0.35,0.06},{0.12,-0.68,-0.13,0.9781,-0.2079,0,0.2079,0.9781,0,0,0,1},{104,44,40},'Fabric',shape='Block'},
{'ArmRag','Part','Left Arm',{0.22,0.3,0.3},{0.05,-0.45,0,-0,-0.9848,0.1736,1,-0,0,0,0.1736,0.9848},{104,44,40},'Fabric',shape='Cylinder'},
{'Thumb','Part','Left Arm',{0.22,0.06,0.06},{0.075,-1.065,-0.175,0.2594,0.4335,0.863,-0.8581,0.5135,-0,-0.4432,-0.7405,0.5052},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Humerus','Part','Left Arm',{0.844,0.17,0.17},{0.225,0.335,0,-0.1895,-0.9818,-0.0148,-0.9819,0.1895,-0,0.0028,0.0145,-0.9999},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Shorts','Part','Right Leg',{0.68,0.75,0.62},{0.02,0.78,0,0.9986,-0.0523,0,0.0523,0.9986,0,0,0,1},{96,80,62},'Fabric',shape='Block'},
{'Femur','Part','Right Leg',{0.97,0.2,0.2},{0,0.4,0,0.0016,0.5369,-0.8437,-1,0.0029,-0,0.0024,0.8437,0.5369},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Knee','Part','Right Leg',{0.3,0.3,0.3},{0,-0.08,-0.04,1,0,0,0,1,0,0,0,1},{194,182,146},'SmoothPlastic',shape='Ball'},
{'PantsTatter','Part','Right Leg',{0.24,0.36,0.6},{-0.17,0.27,0,0.9945,-0.1045,0,0.1045,0.9945,0,0,0,1},{96,80,62},'Fabric',shape='Block'},
{'BootFoot','Part','Right Leg',{0.5,0.32,0.78},{0,-0.84,-0.16,1,0,0,0,1,0,0,0,1},{56,38,28},'Leather',shape='Block'},
{'BootCuff','Part','Right Leg',{0.14,0.66,0.66},{0,-0.3,0.02,-0,-1,0,0.9945,-0,-0.1045,0.1045,-0,0.9945},{70,48,34},'Leather',shape='Cylinder'},
{'BootShaft','Part','Right Leg',{0.6,0.55,0.55},{0,-0.6,0.02,-0,-1,0,1,-0,0,0,0,1},{56,38,28},'Leather',shape='Cylinder'},
{'PantsTatter','Part','Right Leg',{0.24,0.22,0.6},{0.18,0.34,0,0.9903,0.1392,0,-0.1392,0.9903,0,0,0,1},{96,80,62},'Fabric',shape='Block'},
{'Tibia','Part','Right Leg',{0.373,0.15,0.15},{0,-0.24,0.01,0.0044,0.0628,-0.998,-0.9976,0.0693,-0,0.0692,0.9956,0.0629},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Blade','Part','Right Arm',{0.05,0.32,0.82},{0,-0.951,-1.717,1,0,0,0,0.9925,-0.1219,0,0.1219,0.9925},{112,108,100},'CorrodedMetal',shape='Block',grp='Cutlass'},
{'Pommel','Part','Right Arm',{0.2,0.2,0.2},{0,-1,0.27,1,0,0,0,1,0,0,0,1},{196,152,62},'Metal',shape='Ball',grp='Cutlass'},
{'Handle','Part','Right Arm',{0.55,0.15,0.15},{0,-1,-0.04,-0,0,1,0,1,0,-1,0,-0},{42,28,20},'Wood',shape='Cylinder',grp='Cutlass'},
{'RustSpot','Part','Right Arm',{0.06,0.14,0.3},{0,-0.95,-1,1,0,0,0,1,0,0,0,1},{110,58,32},'CorrodedMetal',shape='Block',grp='Cutlass'},
{'Blade','Part','Right Arm',{0.05,0.34,0.92},{0,-1,-0.87,1,0,0,0,1,0,0,0,1},{112,108,100},'CorrodedMetal',shape='Block',grp='Cutlass'},
{'Guard','Part','Right Arm',{0.1,0.42,0.12},{0,-1.04,-0.36,1,0,0,0,1,0,0,0,1},{196,152,62},'Metal',shape='Block',grp='Cutlass'},
{'KnuckleBow','Part','Right Arm',{0.622,0.06,0.06},{0,-1.22,-0.06,0.0023,-0.0002,-1,0.0663,0.9978,0,0.9978,-0.0663,0.0023},{196,152,62},'Metal',shape='Cylinder',grp='Cutlass'},
{'BladeTip','WedgePart','Right Arm',{0.05,0.29,0.5},{0,-0.635,-2.919,-1,0,0,-0,-0.9135,-0.4067,-0,-0.4067,0.9135},{112,108,100},'CorrodedMetal',grp='Cutlass'},
{'Blade','Part','Right Arm',{0.05,0.29,0.62},{0,-0.82,-2.402,1,0,0,0,0.9613,-0.2756,0,0.2756,0.9613},{112,108,100},'CorrodedMetal',shape='Block',grp='Cutlass'},
{'FingersCurl','Part','Right Arm',{0.3,0.09,0.28},{0.02,-1.12,0,1,0,0,0,1,0,0,0,1},{194,182,146},'SmoothPlastic',shape='Block'},
{'Radius','Part','Right Arm',{0.8,0.1,0.1},{-0.075,-0.425,-0.042,0.1979,0.9791,-0.0475,-0.9802,0.1981,-0,0.0094,0.0466,0.9989},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'ShoulderBall','Part','Right Arm',{0.4,0.4,0.4},{-0.3,0.72,0,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Ball'},
{'Elbow','Part','Right Arm',{0.27,0.27,0.27},{-0.15,-0.05,0.02,1,0,0,0,1,0,0,0,1},{194,182,146},'SmoothPlastic',shape='Ball'},
{'Ulna','Part','Right Arm',{0.793,0.08,0.08},{-0.075,-0.425,0.048,0.1979,0.9791,-0.0475,-0.9802,0.1981,-0,0.0094,0.0466,0.9989},{194,182,146},'SmoothPlastic',shape='Cylinder'},
{'Humerus','Part','Right Arm',{0.844,0.17,0.17},{-0.225,0.335,0,0.1929,0.9811,-0.0145,-0.9812,0.1929,-0,0.0028,0.0143,0.9999},{214,203,170},'SmoothPlastic',shape='Cylinder'},
{'Thumb','Part','Right Arm',{0.2,0.08,0.08},{0.04,-0.88,-0.17,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'Palm','Part','Right Arm',{0.1,0.32,0.3},{0.13,-0.97,0,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'FingerTips','Part','Right Arm',{0.08,0.2,0.26},{-0.12,-1.04,0,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'EyeSocketR','Part','Head',{0.44,0.44,0.24},{0.3,0.45,-0.6,1,0,0,0,1,0,0,0,1},{18,20,16},'SmoothPlastic',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'Cheekbones','Part','Head',{1.2,0.6,1.15},{0,0.1,-0.12,1,0,0,0,1,0,0,0,1},{214,203,170},'Limestone',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'Cranium','Part','Head',{1.5,1.35,1.55},{0,0.6,0.05,1,0,0,0,1,0,0,0,1},{214,203,170},'Limestone',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'Tooth','Part','Head',{0.11,0.15,0.08},{0.13,-0.15,-0.585,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'HatFlap','Part','Head',{1.75,0.46,0.07},{0.323,1.146,-0.645,-0.4963,0.2383,0.8348,-0.1362,0.9283,-0.3459,-0.8574,-0.2854,-0.4283},{46,38,34},'Fabric',shape='Block'},
{'HatFlap','Part','Head',{2.35,0.46,0.07},{-0.742,1.037,-0.392,-0.4963,-0.461,-0.7357,0.0148,0.8428,-0.538,0.868,-0.2779,-0.4114},{46,38,34},'Fabric',shape='Block'},
{'BrowL','Part','Head',{0.42,0.13,0.26},{-0.27,0.69,-0.64,0.9613,0.2756,0,-0.2756,0.9613,0,0,0,1},{194,182,146},'Limestone',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'MossPatch','Part','Head',{0.5,0.32,0.22},{-0.3,0.45,0.66,1,0,0,0,1,0,0,0,1},{104,122,74},'Slate',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'Tooth','Part','Head',{0.11,0.15,0.08},{0,-0.15,-0.6,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'NoseHole','Part','Head',{0.17,0.22,0.12},{0,0.2,-0.68,1,0,0,0,1,0,0,0,1},{18,20,16},'SmoothPlastic',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'BrowR','Part','Head',{0.42,0.13,0.26},{0.27,0.69,-0.64,0.9613,-0.2756,0,0.2756,0.9613,0,0,0,1},{194,182,146},'Limestone',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'Tooth','Part','Head',{0.11,0.15,0.08},{0.26,-0.15,-0.539,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'Jaw','Part','Head',{0.92,0.3,0.72},{0,-0.3,-0.3,1,0,0,0,0.9945,0.1045,0,-0.1045,0.9945},{194,182,146},'Limestone',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'MouthGap','Part','Head',{0.8,0.12,0.2},{0,-0.18,-0.5,1,0,0,0,1,0,0,0,1},{18,20,16},'SmoothPlastic',shape='Block'},
{'EyeGlowR','Part','Head',{0.13,0.13,0.13},{0.3,0.43,-0.68,1,0,0,0,1,0,0,0,1},{120,255,140},'Neon',shape='Ball',light={0.6,4,{120,255,140}}},
{'Tooth','Part','Head',{0.11,0.15,0.08},{-0.26,-0.15,-0.539,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'EyeGlowL','Part','Head',{0.13,0.13,0.13},{-0.3,0.43,-0.68,1,0,0,0,1,0,0,0,1},{120,255,140},'Neon',shape='Ball'},
{'Tooth','Part','Head',{0.11,0.15,0.08},{-0.13,-0.15,-0.585,1,0,0,0,1,0,0,0,1},{214,203,170},'SmoothPlastic',shape='Block'},
{'HatFlap','Part','Head',{2.35,0.46,0.07},{-0.14,1.202,0.648,0.9925,-0.1113,0.0496,0.1214,0.9387,-0.3225,-0.0106,0.3262,0.9453},{46,38,34},'Fabric',shape='Block'},
{'EyeSocketL','Part','Head',{0.44,0.44,0.24},{-0.3,0.45,-0.6,1,0,0,0,1,0,0,0,1},{18,20,16},'SmoothPlastic',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'HatBand','Part','Head',{0.12,1.48,1.48},{-0.127,1.033,-0.04,-0.1219,-0.9925,0,0.9888,-0.1214,0.0872,-0.0865,0.0106,0.9962},{122,50,42},'Fabric',shape='Cylinder'},
{'HatCrown','Part','Head',{1.5,0.7,1.55},{-0.134,1.092,-0.045,0.9925,-0.1219,0,0.1214,0.9888,0.0872,-0.0106,-0.0865,0.9962},{46,38,34},'Fabric',shape='Block',mesh={'Sphere',{1,1,1},{0,0,0},''}},
{'HatBrim','Part','Head',{0.08,1.85,1.85},{-0.118,0.963,-0.034,-0.1219,-0.9925,0,0.9888,-0.1214,0.0872,-0.0865,0.0106,0.9962},{46,38,34},'Fabric',shape='Cylinder'},
}
-- stylua: ignore end

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function override(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local enemies = assets and assets:FindFirstChild("Enemies")
	local m = enemies and enemies:FindFirstChild(name)
	if m and m:IsA("Model") then
		local c = m:Clone()
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = false
			end
		end
		local root = c.PrimaryPart
		-- sağ el: SwordId; iki kılıçlılarda sol el: SwordId2
		for i, side in { "", "2" } do
			local swordId = c:GetAttribute("SwordId" .. side)
			if swordId and root then
				local sword = SwordModelBuilder.Build(swordId)
				sword.Name = "Cutlass" .. side -- saldırı uyarısı (kırmızı parlama) bu adı arar
				sword:ScaleTo(c:GetAttribute("SwordScale") or 1)
				local grip = Instance.new("Motor6D")
				grip.Name = "SwordGrip" .. side
				grip.C0 = c:GetAttribute("SwordRest" .. side) or CFrame.new(if i == 1 then 1.5 else -1.5, -1, 0)
				grip.Part0 = root
				grip.Part1 = sword.PrimaryPart
				sword:PivotTo(root.CFrame * grip.C0)
				grip.Parent = root
				sword.Parent = c
			end
		end
		return c
	end
	return nil
end

-- template: Assets.Enemies içindeki şablonun adı (yoksa parça iskelet döner)
function SkeletonModelBuilder.Build(template: string?): Model
	local ov = override(template or "SkeletonPirate_L1")
	if ov then
		return ov
	end

	local model = Instance.new("Model")
	model.Name = "SkeletonPirate"
	local body = {}
	for _, b in BODY do
		local p = Instance.new("Part")
		p.Name = b[1]
		p.Size = Vector3.new(table.unpack(b[2]))
		p.CFrame = b[3]
		p.Color = rgb(BONE)
		p.Transparency = 1
		p.CanCollide = b[1] == "Torso" or b[1] == "Head" or b[1] == "HumanoidRootPart"
		p.Anchored = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		body[b[1]] = p
	end
	body.HumanoidRootPart.CanCollide = false
	model.PrimaryPart = body.HumanoidRootPart

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.MaxHealth = 50
	hum.Health = 50
	hum.WalkSpeed = 8
	hum.DisplayName = "Skeleton Pirate"
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.Parent = model
	Instance.new("Animator").Parent = hum

	for _, m in MOTORS do
		local j = Instance.new("Motor6D")
		j.Name = m[1]
		j.Part0 = body[m[2]]
		j.Part1 = body[m[3]]
		j.C0 = cfc(m[4])
		j.C1 = cfc(m[5])
		j.Parent = body[m[2]]
	end

	local grip = Instance.new("Attachment")
	grip.Name = "RightGripAttachment"
	grip.CFrame = CFrame.new(0, -1, 0)
	grip.Parent = body["Right Arm"]

	local cutlass = Instance.new("Model")
	cutlass.Name = "Cutlass"
	cutlass.Parent = model

	for _, d in PARTS do
		local anchor = body[d[3]]
		local p = Instance.new(d[2])
		p.Name = d[1]
		p.Size = Vector3.new(table.unpack(d[4]))
		p.CFrame = anchor.CFrame * cfc(d[5])
		p.Color = rgb(d[6])
		p.Material = Enum.Material[d[7]]
		if d.shape and p:IsA("Part") then
			p.Shape = Enum.PartType[d.shape]
		end
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = true -- kılıç vuruşu bu parçaları da bulsun
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = d[1] ~= "EyeGlowL" and d[1] ~= "EyeGlowR"
		if d.mesh then
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType[d.mesh[1]]
			sm.Scale = Vector3.new(table.unpack(d.mesh[2]))
			sm.Offset = Vector3.new(table.unpack(d.mesh[3]))
			if d.mesh[4] ~= "" then
				sm.MeshId = d.mesh[4]
			end
			sm.Parent = p
		end
		if d.light then
			local l = Instance.new("PointLight")
			l.Brightness = d.light[1]
			l.Range = d.light[2]
			l.Color = rgb(d.light[3])
			l.Shadows = false
			l.Parent = p
		end
		local w = Instance.new("WeldConstraint")
		w.Part0 = anchor
		w.Part1 = p
		w.Parent = p
		p.Parent = if d.grp == "Cutlass" then cutlass else anchor
	end

	model:SetAttribute("EnemyType", "SkeletonPirate")
	model:SetAttribute("Level", 1)
	return model
end

return SkeletonModelBuilder

// swift-tools-version: 6.0
import PackageDescription
import Foundation
let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().path
let source = "mlx-swift/Source/"
let package = Package(name:"NativeVoice", platforms:[.macOS(.v15)], dependencies:[.package(path:"swift-numerics")], targets:[
 .target(name:"Cmlx",path:source+"Cmlx",sources:["mlx-c/mlx/c"],publicHeadersPath:"include",
 cxxSettings:[.headerSearchPath("mlx-c"),.unsafeFlags(["-I",root+"/Runtime/include"])]),
 .target(name:"cLogSupport",path:source+"cLogSupport"),
 .target(name:"MLX",dependencies:["Cmlx","cLogSupport",.product(name:"Numerics",package:"swift-numerics")],path:source+"MLX",exclude:["GPU+CUDA.swift"]),
 .target(name:"MLXNN",dependencies:["MLX"],path:source+"MLXNN"),
 .target(name:"MLXFFT",dependencies:["MLX"],path:source+"MLXFFT"),
 .target(name:"MLXRandom",dependencies:["MLX"],path:source+"MLXRandom"),
 .target(name:"MLXFast",dependencies:["MLX","Cmlx"],path:source+"MLXFast"),
 .executableTarget(name:"NativeVoice",dependencies:["MLX","MLXNN","MLXFast","MLXFFT","MLXRandom"],path:"App",
 linkerSettings:[.unsafeFlags(["-L",root+"/Runtime/lib","-lmlx","-Xlinker","-rpath","-Xlinker","@executable_path"])])
], swiftLanguageModes:[.v5], cxxLanguageStandard:.cxx20)

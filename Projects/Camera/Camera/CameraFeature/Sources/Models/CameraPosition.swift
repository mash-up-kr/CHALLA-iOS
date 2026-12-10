import CameraCapture

extension CameraPosition {

    mutating func toggle() {
        self = self == .back ? .front : .back
    }
}

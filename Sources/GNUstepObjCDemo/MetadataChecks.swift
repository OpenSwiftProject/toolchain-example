import ObjCDemoKit

private struct MetadataBox<T> {
  var value: T
}

@inline(never)
private func erase<T>(_ value: T) -> Any {
  value
}

@inline(never)
private func identity<T>(_ value: T) -> T { value }

@inline(never)
private func layoutSize<T>(_: T.Type) -> Int { MemoryLayout<T>.size }

@inline(never)
private func layoutStride<T>(_: T.Type) -> Int { MemoryLayout<T>.stride }

@inline(never)
private func makeProbe() -> Any {
  erase(MakeObjCMetadataProbe())
}

@inline(never)
private func copyProbe(_ value: Any) {
  let copies = MetadataBox(value: [value, value])
  precondition(copies.value.allSatisfy { $0 is ObjCMetadataProbe })
  let object = value as AnyObject
  precondition(object is ObjCMetadataProbe)
  withExtendedLifetime((copies, object)) {
    precondition(ObjCMetadataProbeLiveCount() == 1)
  }
}

func checkMetadata(_ greeter: ObjCGreeter) {
  let erased = erase(greeter)
  precondition(type(of: erased) == ObjCGreeter.self)
  precondition(_typeByName("So11ObjCGreeterC") == ObjCGreeter.self)
  precondition(String(reflecting: ObjCGreeter.self).hasSuffix(".ObjCGreeter"))
  precondition(_getSuperclass(ObjCGreeter.self) == NSObject.self)
  let erasedType = erase(ObjCGreeter.self)
  precondition(erasedType is ObjCGreeter.Type)
  precondition(erasedType is NSObject.Type)
  precondition(!(erasedType is NSString.Type))
  precondition((erasedType as! ObjCGreeter.Type) == ObjCGreeter.self)
  precondition(erased is ObjCGreeter)
  precondition(erased is NSObject)
  precondition(!(erased is NSString))
  precondition(!(erase(42) is ObjCGreeter))
  precondition((erased as? ObjCGreeter)?.itemCount() == 4)
  let boxed = identity(MetadataBox(value: greeter))
  precondition(boxed.value === greeter)
  let nestedSome: ObjCGreeter?? = .some(.some(greeter))
  let nestedNone: ObjCGreeter?? = .some(.none)
  let outerNone: ObjCGreeter?? = .none
  precondition(identity(nestedSome)!! === greeter)
  precondition(identity(nestedNone) != nil && identity(nestedNone)! == nil)
  precondition(identity(outerNone) == nil)
  precondition(layoutSize(ObjCGreeter??.self) == MemoryLayout<ObjCGreeter??>.size)
  precondition(layoutStride(ObjCGreeter??.self) == MemoryLayout<ObjCGreeter??>.stride)
  let nestedValues = identity([nestedSome, nestedNone, outerNone])
  precondition(nestedValues[0]!! === greeter)
  precondition(nestedValues[1] != nil && nestedValues[1]! == nil)
  precondition(nestedValues[2] == nil)
  let object: AnyObject = greeter
  precondition(type(of: object) == ObjCGreeter.self)
  let extracted = erased as AnyObject
  precondition(type(of: extracted) == ObjCGreeter.self)
  precondition(extracted === greeter)
  precondition(Mirror(reflecting: erased).displayStyle == .class)

  precondition(ObjCMetadataProbeLiveCount() == 0)
  var probe: Any? = makeProbe()
  precondition(ObjCMetadataProbeLiveCount() == 1)
  copyProbe(probe!)
  probe = nil
  precondition(ObjCMetadataProbeLiveCount() == 0)
  print("Swift verified GNUstep metadata and lifetime")
}

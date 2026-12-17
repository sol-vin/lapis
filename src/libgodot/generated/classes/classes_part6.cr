# Generated classes part 6 (in topological order)
module Godot
  module MethodBinds
    module UPNP
      @@mb_get_device_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_device_count : Void*
        addr = @@mb_get_device_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "get_device_count", 3905245786_i64)
        @@mb_get_device_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_device : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_device : Void*
        addr = @@mb_get_device
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "get_device", 2193290270_i64)
        @@mb_get_device = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_device : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_device : Void*
        addr = @@mb_add_device
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "add_device", 986715920_i64)
        @@mb_add_device = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_device : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_device : Void*
        addr = @@mb_set_device
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "set_device", 3015133723_i64)
        @@mb_set_device = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_device : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_device : Void*
        addr = @@mb_remove_device
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "remove_device", 1286410249_i64)
        @@mb_remove_device = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_clear_devices : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_clear_devices : Void*
        addr = @@mb_clear_devices
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "clear_devices", 3218959716_i64)
        @@mb_clear_devices = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_gateway : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_gateway : Void*
        addr = @@mb_get_gateway
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "get_gateway", 2276800779_i64)
        @@mb_get_gateway = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_discover : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_discover : Void*
        addr = @@mb_discover
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "discover", 1575334765_i64)
        @@mb_discover = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_query_external_address : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_query_external_address : Void*
        addr = @@mb_query_external_address
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "query_external_address", 201670096_i64)
        @@mb_query_external_address = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_port_mapping : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_port_mapping : Void*
        addr = @@mb_add_port_mapping
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "add_port_mapping", 818314583_i64)
        @@mb_add_port_mapping = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_delete_port_mapping : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_delete_port_mapping : Void*
        addr = @@mb_delete_port_mapping
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "delete_port_mapping", 3444187325_i64)
        @@mb_delete_port_mapping = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_discover_multicast_if : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_discover_multicast_if : Void*
        addr = @@mb_set_discover_multicast_if
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "set_discover_multicast_if", 83702148_i64)
        @@mb_set_discover_multicast_if = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_discover_multicast_if : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_discover_multicast_if : Void*
        addr = @@mb_get_discover_multicast_if
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "get_discover_multicast_if", 201670096_i64)
        @@mb_get_discover_multicast_if = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_discover_local_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_discover_local_port : Void*
        addr = @@mb_set_discover_local_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "set_discover_local_port", 1286410249_i64)
        @@mb_set_discover_local_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_discover_local_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_discover_local_port : Void*
        addr = @@mb_get_discover_local_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "get_discover_local_port", 3905245786_i64)
        @@mb_get_discover_local_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_discover_ipv6 : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_discover_ipv6 : Void*
        addr = @@mb_set_discover_ipv6
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "set_discover_ipv6", 2586408642_i64)
        @@mb_set_discover_ipv6 = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_discover_ipv6 : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_discover_ipv6 : Void*
        addr = @@mb_is_discover_ipv6
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNP", "is_discover_ipv6", 36873697_i64)
        @@mb_is_discover_ipv6 = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class UPNP < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum UPNPResult : Int64
      UpnpResultSuccess = 0_i64
      UpnpResultNotAuthorized = 1_i64
      UpnpResultPortMappingNotFound = 2_i64
      UpnpResultInconsistentParameters = 3_i64
      UpnpResultNoSuchEntryInArray = 4_i64
      UpnpResultActionFailed = 5_i64
      UpnpResultSrcIpWildcardNotPermitted = 6_i64
      UpnpResultExtPortWildcardNotPermitted = 7_i64
      UpnpResultIntPortWildcardNotPermitted = 8_i64
      UpnpResultRemoteHostMustBeWildcard = 9_i64
      UpnpResultExtPortMustBeWildcard = 10_i64
      UpnpResultNoPortMapsAvailable = 11_i64
      UpnpResultConflictWithOtherMechanism = 12_i64
      UpnpResultConflictWithOtherMapping = 13_i64
      UpnpResultSamePortValuesRequired = 14_i64
      UpnpResultOnlyPermanentLeaseSupported = 15_i64
      UpnpResultInvalidGateway = 16_i64
      UpnpResultInvalidPort = 17_i64
      UpnpResultInvalidProtocol = 18_i64
      UpnpResultInvalidDuration = 19_i64
      UpnpResultInvalidArgs = 20_i64
      UpnpResultInvalidResponse = 21_i64
      UpnpResultInvalidParam = 22_i64
      UpnpResultHttpError = 23_i64
      UpnpResultSocketError = 24_i64
      UpnpResultMemAllocError = 25_i64
      UpnpResultNoGateway = 26_i64
      UpnpResultNoDevices = 27_i64
      UpnpResultUnknownError = 28_i64
    end
    def get_device_count() : Int64
      mb = ::Godot::MethodBinds::UPNP.mb_get_device_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_device(index : Int64) : UPNPDevice
      mb = ::Godot::MethodBinds::UPNP.mb_get_device
      val_0 = index.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), UPNPDevice)
    end
    # Nil-safe live accessor for `get_device` (returns `nil` when null or freed)
    def get_device?(index : Int64) : UPNPDevice?
      get_device(index).if_alive
    end
    def add_device(device : UPNPDevice?) : Void
      mb = ::Godot::MethodBinds::UPNP.mb_add_device
      arg_ptr_0 = device ? device.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_device(index : Int64, device : UPNPDevice?) : Void
      mb = ::Godot::MethodBinds::UPNP.mb_set_device
      val_0 = index.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      arg_ptr_1 = device ? device.live_pointer : Pointer(Void).null
      arg_1 = pointerof(arg_ptr_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def remove_device(index : Int64) : Void
      mb = ::Godot::MethodBinds::UPNP.mb_remove_device
      val_0 = index.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def clear_devices() : Void
      mb = ::Godot::MethodBinds::UPNP.mb_clear_devices
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_gateway() : UPNPDevice
      mb = ::Godot::MethodBinds::UPNP.mb_get_gateway
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, UPNPDevice)
    end
    # Nil-safe live accessor for `get_gateway` (returns `nil` when null or freed)
    def get_gateway?() : UPNPDevice?
      get_gateway().if_alive
    end
    # Nil-safe shorthand accessor for `get_gateway?`
    def gateway? : UPNPDevice?
      get_gateway?
    end
    def discover(timeout : Int64 = 2000_i64, ttl : Int64 = 2_i64, device_filter : String = "InternetGatewayDevice") : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::UPNP.mb_discover
      val_0 = timeout.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = ttl.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(device_filter)
      arg_2 = str_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_2)
      end
    end
    def query_external_address() : String
      godot_call_str("query_external_address")
    end
    def add_port_mapping(port : Int64, port_internal : Int64 = 0_i64, desc : String = "", proto : String = "UDP", duration : Int64 = 0_i64) : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::UPNP.mb_add_port_mapping
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = port_internal.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(desc)
      arg_2 = str_2
      str_3 = Bridge.make_string(proto)
      arg_3 = str_3
      val_4 = duration.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_2)
        Bridge.free_string(str_3)
      end
    end
    def delete_port_mapping(port : Int64, proto : String = "UDP") : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::UPNP.mb_delete_port_mapping
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(proto)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_1)
      end
    end
    def set_discover_multicast_if(m_if : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UPNP.mb_set_discover_multicast_if
      str_0 = Bridge.make_string(m_if)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_discover_multicast_if() : String
      godot_call_str("get_discover_multicast_if")
    end
    def set_discover_local_port(port : Int64) : Void
      mb = ::Godot::MethodBinds::UPNP.mb_set_discover_local_port
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_discover_local_port() : Int64
      mb = ::Godot::MethodBinds::UPNP.mb_get_discover_local_port
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_discover_ipv6(ipv6 : Bool) : Void
      mb = ::Godot::MethodBinds::UPNP.mb_set_discover_ipv6
      val_0 = ipv6
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_discover_ipv6() : Bool
      mb = ::Godot::MethodBinds::UPNP.mb_is_discover_ipv6
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_discover_ipv6`
    def is_discover_ipv6?() : Bool
      is_discover_ipv6()
    end
    # Predicate alias for `is_discover_ipv6`
    def discover_ipv6?() : Bool
      is_discover_ipv6()
    end
    # Property `discover_multicast_if` getter
    def discover_multicast_if
      get_discover_multicast_if
    end
    # Property `discover_multicast_if` setter
    def discover_multicast_if=(val)
      set_discover_multicast_if(val)
    end
    # Property `discover_local_port` getter
    def discover_local_port
      get_discover_local_port
    end
    # Property `discover_local_port` setter
    def discover_local_port=(val : Int | Enum)
      set_discover_local_port(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `discover_ipv6` getter
    def discover_ipv6
      is_discover_ipv6
    end
    # Property `discover_ipv6` setter
    def discover_ipv6=(val)
      set_discover_ipv6(val)
    end
  end
  module MethodBinds
    module UPNPDevice
      @@mb_is_valid_gateway : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_valid_gateway : Void*
        addr = @@mb_is_valid_gateway
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "is_valid_gateway", 36873697_i64)
        @@mb_is_valid_gateway = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_query_external_address : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_query_external_address : Void*
        addr = @@mb_query_external_address
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "query_external_address", 201670096_i64)
        @@mb_query_external_address = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_port_mapping : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_port_mapping : Void*
        addr = @@mb_add_port_mapping
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "add_port_mapping", 818314583_i64)
        @@mb_add_port_mapping = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_delete_port_mapping : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_delete_port_mapping : Void*
        addr = @@mb_delete_port_mapping
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "delete_port_mapping", 3444187325_i64)
        @@mb_delete_port_mapping = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_description_url : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_description_url : Void*
        addr = @@mb_set_description_url
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "set_description_url", 83702148_i64)
        @@mb_set_description_url = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_description_url : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_description_url : Void*
        addr = @@mb_get_description_url
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "get_description_url", 201670096_i64)
        @@mb_get_description_url = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_service_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_service_type : Void*
        addr = @@mb_set_service_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "set_service_type", 83702148_i64)
        @@mb_set_service_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_service_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_service_type : Void*
        addr = @@mb_get_service_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "get_service_type", 201670096_i64)
        @@mb_get_service_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_igd_control_url : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_igd_control_url : Void*
        addr = @@mb_set_igd_control_url
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "set_igd_control_url", 83702148_i64)
        @@mb_set_igd_control_url = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_igd_control_url : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_igd_control_url : Void*
        addr = @@mb_get_igd_control_url
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "get_igd_control_url", 201670096_i64)
        @@mb_get_igd_control_url = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_igd_service_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_igd_service_type : Void*
        addr = @@mb_set_igd_service_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "set_igd_service_type", 83702148_i64)
        @@mb_set_igd_service_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_igd_service_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_igd_service_type : Void*
        addr = @@mb_get_igd_service_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "get_igd_service_type", 201670096_i64)
        @@mb_get_igd_service_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_igd_our_addr : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_igd_our_addr : Void*
        addr = @@mb_set_igd_our_addr
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "set_igd_our_addr", 83702148_i64)
        @@mb_set_igd_our_addr = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_igd_our_addr : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_igd_our_addr : Void*
        addr = @@mb_get_igd_our_addr
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "get_igd_our_addr", 201670096_i64)
        @@mb_get_igd_our_addr = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_igd_status : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_igd_status : Void*
        addr = @@mb_set_igd_status
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "set_igd_status", 519504122_i64)
        @@mb_set_igd_status = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_igd_status : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_igd_status : Void*
        addr = @@mb_get_igd_status
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UPNPDevice", "get_igd_status", 180887011_i64)
        @@mb_get_igd_status = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class UPNPDevice < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum IGDStatus : Int64
      IgdStatusOk = 0_i64
      IgdStatusHttpError = 1_i64
      IgdStatusHttpEmpty = 2_i64
      IgdStatusNoUrls = 3_i64
      IgdStatusNoIgd = 4_i64
      IgdStatusDisconnected = 5_i64
      IgdStatusUnknownDevice = 6_i64
      IgdStatusInvalidControl = 7_i64
      IgdStatusMallocError = 8_i64
      IgdStatusUnknownError = 9_i64
    end
    def is_valid_gateway() : Bool
      mb = ::Godot::MethodBinds::UPNPDevice.mb_is_valid_gateway
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_valid_gateway`
    def is_valid_gateway?() : Bool
      is_valid_gateway()
    end
    # Predicate alias for `is_valid_gateway`
    def valid_gateway?() : Bool
      is_valid_gateway()
    end
    def query_external_address() : String
      godot_call_str("query_external_address")
    end
    def add_port_mapping(port : Int64, port_internal : Int64 = 0_i64, desc : String = "", proto : String = "UDP", duration : Int64 = 0_i64) : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::UPNPDevice.mb_add_port_mapping
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = port_internal.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(desc)
      arg_2 = str_2
      str_3 = Bridge.make_string(proto)
      arg_3 = str_3
      val_4 = duration.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_2)
        Bridge.free_string(str_3)
      end
    end
    def delete_port_mapping(port : Int64, proto : String = "UDP") : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::UPNPDevice.mb_delete_port_mapping
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(proto)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_1)
      end
    end
    def set_description_url(url : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UPNPDevice.mb_set_description_url
      str_0 = Bridge.make_string(url)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_description_url() : String
      godot_call_str("get_description_url")
    end
    def set_service_type(get_type : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UPNPDevice.mb_set_service_type
      str_0 = Bridge.make_string(get_type)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_service_type() : String
      godot_call_str("get_service_type")
    end
    def set_igd_control_url(url : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UPNPDevice.mb_set_igd_control_url
      str_0 = Bridge.make_string(url)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_igd_control_url() : String
      godot_call_str("get_igd_control_url")
    end
    def set_igd_service_type(get_type : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UPNPDevice.mb_set_igd_service_type
      str_0 = Bridge.make_string(get_type)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_igd_service_type() : String
      godot_call_str("get_igd_service_type")
    end
    def set_igd_our_addr(addr : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UPNPDevice.mb_set_igd_our_addr
      str_0 = Bridge.make_string(addr)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_igd_our_addr() : String
      godot_call_str("get_igd_our_addr")
    end
    def set_igd_status(status : IGDStatus | Int) : Void
      mb = ::Godot::MethodBinds::UPNPDevice.mb_set_igd_status
      val_0 = status.is_a?(Int) ? status.to_i64 : status.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_igd_status() : IGDStatus
      mb = ::Godot::MethodBinds::UPNPDevice.mb_get_igd_status
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, IGDStatus)
    end
    # Property `description_url` getter
    def description_url
      get_description_url
    end
    # Property `description_url` setter
    def description_url=(val)
      set_description_url(val)
    end
    # Property `service_type` getter
    def service_type
      get_service_type
    end
    # Property `service_type` setter
    def service_type=(val)
      set_service_type(val)
    end
    # Property `igd_control_url` getter
    def igd_control_url
      get_igd_control_url
    end
    # Property `igd_control_url` setter
    def igd_control_url=(val)
      set_igd_control_url(val)
    end
    # Property `igd_service_type` getter
    def igd_service_type
      get_igd_service_type
    end
    # Property `igd_service_type` setter
    def igd_service_type=(val)
      set_igd_service_type(val)
    end
    # Property `igd_our_addr` getter
    def igd_our_addr
      get_igd_our_addr
    end
    # Property `igd_our_addr` setter
    def igd_our_addr=(val)
      set_igd_our_addr(val)
    end
    # Property `igd_status` getter
    def igd_status
      get_igd_status
    end
    # Property `igd_status` setter
    def igd_status=(val : Int | Enum)
      set_igd_status(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module UndoRedo
      @@mb_create_action : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_action : Void*
        addr = @@mb_create_action
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "create_action", 3171901514_i64)
        @@mb_create_action = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_commit_action : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_commit_action : Void*
        addr = @@mb_commit_action
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "commit_action", 3216645846_i64)
        @@mb_commit_action = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_committing_action : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_committing_action : Void*
        addr = @@mb_is_committing_action
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "is_committing_action", 36873697_i64)
        @@mb_is_committing_action = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_do_method : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_do_method : Void*
        addr = @@mb_add_do_method
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "add_do_method", 1611583062_i64)
        @@mb_add_do_method = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_undo_method : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_undo_method : Void*
        addr = @@mb_add_undo_method
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "add_undo_method", 1611583062_i64)
        @@mb_add_undo_method = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_do_property : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_do_property : Void*
        addr = @@mb_add_do_property
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "add_do_property", 1017172818_i64)
        @@mb_add_do_property = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_undo_property : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_undo_property : Void*
        addr = @@mb_add_undo_property
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "add_undo_property", 1017172818_i64)
        @@mb_add_undo_property = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_do_reference : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_do_reference : Void*
        addr = @@mb_add_do_reference
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "add_do_reference", 3975164845_i64)
        @@mb_add_do_reference = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_undo_reference : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_undo_reference : Void*
        addr = @@mb_add_undo_reference
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "add_undo_reference", 3975164845_i64)
        @@mb_add_undo_reference = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_start_force_keep_in_merge_ends : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_start_force_keep_in_merge_ends : Void*
        addr = @@mb_start_force_keep_in_merge_ends
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "start_force_keep_in_merge_ends", 3218959716_i64)
        @@mb_start_force_keep_in_merge_ends = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_end_force_keep_in_merge_ends : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_end_force_keep_in_merge_ends : Void*
        addr = @@mb_end_force_keep_in_merge_ends
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "end_force_keep_in_merge_ends", 3218959716_i64)
        @@mb_end_force_keep_in_merge_ends = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_history_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_history_count : Void*
        addr = @@mb_get_history_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "get_history_count", 2455072627_i64)
        @@mb_get_history_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_current_action : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_current_action : Void*
        addr = @@mb_get_current_action
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "get_current_action", 2455072627_i64)
        @@mb_get_current_action = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_action_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_action_name : Void*
        addr = @@mb_get_action_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "get_action_name", 990163283_i64)
        @@mb_get_action_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_clear_history : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_clear_history : Void*
        addr = @@mb_clear_history
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "clear_history", 3216645846_i64)
        @@mb_clear_history = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_current_action_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_current_action_name : Void*
        addr = @@mb_get_current_action_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "get_current_action_name", 201670096_i64)
        @@mb_get_current_action_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_undo : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_undo : Void*
        addr = @@mb_has_undo
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "has_undo", 36873697_i64)
        @@mb_has_undo = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_redo : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_redo : Void*
        addr = @@mb_has_redo
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "has_redo", 36873697_i64)
        @@mb_has_redo = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_version : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_version : Void*
        addr = @@mb_get_version
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "get_version", 3905245786_i64)
        @@mb_get_version = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_max_steps : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_max_steps : Void*
        addr = @@mb_set_max_steps
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "set_max_steps", 1286410249_i64)
        @@mb_set_max_steps = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_max_steps : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_max_steps : Void*
        addr = @@mb_get_max_steps
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "get_max_steps", 3905245786_i64)
        @@mb_get_max_steps = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_redo : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_redo : Void*
        addr = @@mb_redo
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "redo", 2240911060_i64)
        @@mb_redo = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_undo : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_undo : Void*
        addr = @@mb_undo
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UndoRedo", "undo", 2240911060_i64)
        @@mb_undo = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class UndoRedo < Godot::Object
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum MergeMode : Int64
      MergeDisable = 0_i64
      MergeEnds = 1_i64
      MergeAll = 2_i64
    end
    def create_action(name : String, merge_mode : MergeMode | Int = 0, backward_undo_ops : Bool = false) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UndoRedo.mb_create_action
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      val_1 = merge_mode.is_a?(Int) ? merge_mode.to_i64 : merge_mode.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = backward_undo_ops
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def commit_action(execute : Bool = true) : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_commit_action
      val_0 = execute
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_committing_action() : Bool
      mb = ::Godot::MethodBinds::UndoRedo.mb_is_committing_action
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_committing_action`
    def is_committing_action?() : Bool
      is_committing_action()
    end
    # Predicate alias for `is_committing_action`
    def committing_action?() : Bool
      is_committing_action()
    end
    def add_do_method(callable : Pointer(Void)) : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_add_do_method
      val_0 = callable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def add_undo_method(callable : Pointer(Void)) : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_add_undo_method
      val_0 = callable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def add_do_property(object : Godot::Object?, property : String, value : Pointer(Void)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UndoRedo.mb_add_do_property
      arg_ptr_0 = object ? object.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      sn_1 = Bridge.make_string_name(property)
      arg_1 = sn_1
      val_2 = value
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_1)
      end
    end
    def add_undo_property(object : Godot::Object?, property : String, value : Pointer(Void)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::UndoRedo.mb_add_undo_property
      arg_ptr_0 = object ? object.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      sn_1 = Bridge.make_string_name(property)
      arg_1 = sn_1
      val_2 = value
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_1)
      end
    end
    def add_do_reference(object : Godot::Object?) : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_add_do_reference
      arg_ptr_0 = object ? object.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def add_undo_reference(object : Godot::Object?) : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_add_undo_reference
      arg_ptr_0 = object ? object.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def start_force_keep_in_merge_ends() : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_start_force_keep_in_merge_ends
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def end_force_keep_in_merge_ends() : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_end_force_keep_in_merge_ends
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_history_count() : Int64
      mb = ::Godot::MethodBinds::UndoRedo.mb_get_history_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_current_action() : Int64
      mb = ::Godot::MethodBinds::UndoRedo.mb_get_current_action
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_action_name(id : Int64) : String
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_call_str("get_action_name", id)
    end
    def clear_history(increase_version : Bool = true) : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_clear_history
      val_0 = increase_version
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_current_action_name() : String
      godot_call_str("get_current_action_name")
    end
    def has_undo() : Bool
      mb = ::Godot::MethodBinds::UndoRedo.mb_has_undo
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `has_undo`
    def has_undo?() : Bool
      has_undo()
    end
    def has_redo() : Bool
      mb = ::Godot::MethodBinds::UndoRedo.mb_has_redo
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `has_redo`
    def has_redo?() : Bool
      has_redo()
    end
    def get_version() : Int64
      mb = ::Godot::MethodBinds::UndoRedo.mb_get_version
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_max_steps(max_steps : Int64) : Void
      mb = ::Godot::MethodBinds::UndoRedo.mb_set_max_steps
      val_0 = max_steps.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_max_steps() : Int64
      mb = ::Godot::MethodBinds::UndoRedo.mb_get_max_steps
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def redo_val() : Bool
      mb = ::Godot::MethodBinds::UndoRedo.mb_redo
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `redo_val`
    def redo_val?() : Bool
      redo_val()
    end
    def undo() : Bool
      mb = ::Godot::MethodBinds::UndoRedo.mb_undo
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `undo`
    def undo?() : Bool
      undo()
    end
    # Property `max_steps` getter
    def max_steps
      get_max_steps
    end
    # Property `max_steps` setter
    def max_steps=(val : Int | Enum)
      set_max_steps(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    godot_signal version_changed
  end
  module MethodBinds
    module UniformSetCacheRD
      @@mb_get_cache : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_cache : Void*
        addr = @@mb_get_cache
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("UniformSetCacheRD", "get_cache", 658571723_i64)
        @@mb_get_cache = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class UniformSetCacheRD < Godot::Object
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def self.get_cache(shader : Int64, set : Int64, uniforms : Enumerable(Godot::RDUniform)) : Int64
      mb = ::Godot::MethodBinds::UniformSetCacheRD.mb_get_cache
      val_0 = shader
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = set.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      arr_2 = Bridge.make_godot_array(uniforms, 24, "RDUniform")
      arg_2 = arr_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_int(mb, Pointer(Void).null, args.to_unsafe.as(Void**))
    ensure
      Bridge.free_godot_container(28, arr_2)
    end
    # Instance convenience delegator for static method `get_cache`
    def get_cache(shader : Int64, set : Int64, uniforms : Enumerable(Godot::RDUniform)) : Int64
      self.class.get_cache(shader, set, uniforms)
    end
  end
  class VFlowContainer < Godot::FlowContainer
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VScrollBar < Godot::ScrollBar
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VSeparator < Godot::Separator
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VSlider < Godot::Slider
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VSplitContainer < Godot::SplitContainer
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VehicleBody3D
      @@mb_set_engine_force : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_engine_force : Void*
        addr = @@mb_set_engine_force
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleBody3D", "set_engine_force", 373806689_i64)
        @@mb_set_engine_force = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_engine_force : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_engine_force : Void*
        addr = @@mb_get_engine_force
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleBody3D", "get_engine_force", 1740695150_i64)
        @@mb_get_engine_force = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_brake : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_brake : Void*
        addr = @@mb_set_brake
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleBody3D", "set_brake", 373806689_i64)
        @@mb_set_brake = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_brake : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_brake : Void*
        addr = @@mb_get_brake
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleBody3D", "get_brake", 1740695150_i64)
        @@mb_get_brake = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_steering : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_steering : Void*
        addr = @@mb_set_steering
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleBody3D", "set_steering", 373806689_i64)
        @@mb_set_steering = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_steering : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_steering : Void*
        addr = @@mb_get_steering
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleBody3D", "get_steering", 1740695150_i64)
        @@mb_get_steering = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VehicleBody3D < Godot::RigidBody3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_engine_force(engine_force : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleBody3D.mb_set_engine_force
      val_0 = engine_force.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_engine_force() : Float64
      mb = ::Godot::MethodBinds::VehicleBody3D.mb_get_engine_force
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_brake(brake : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleBody3D.mb_set_brake
      val_0 = brake.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_brake() : Float64
      mb = ::Godot::MethodBinds::VehicleBody3D.mb_get_brake
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_steering(steering : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleBody3D.mb_set_steering
      val_0 = steering.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_steering() : Float64
      mb = ::Godot::MethodBinds::VehicleBody3D.mb_get_steering
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `engine_force` getter
    def engine_force
      get_engine_force
    end
    # Property `engine_force` setter
    def engine_force=(val : Number)
      set_engine_force(val.to_f64)
    end
    # Property `brake` getter
    def brake
      get_brake
    end
    # Property `brake` setter
    def brake=(val : Number)
      set_brake(val.to_f64)
    end
    # Property `steering` getter
    def steering
      get_steering
    end
    # Property `steering` setter
    def steering=(val : Number)
      set_steering(val.to_f64)
    end
  end
  module MethodBinds
    module VehicleWheel3D
      @@mb_set_radius : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_radius : Void*
        addr = @@mb_set_radius
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_radius", 373806689_i64)
        @@mb_set_radius = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_radius : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_radius : Void*
        addr = @@mb_get_radius
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_radius", 1740695150_i64)
        @@mb_get_radius = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_suspension_rest_length : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_suspension_rest_length : Void*
        addr = @@mb_set_suspension_rest_length
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_suspension_rest_length", 373806689_i64)
        @@mb_set_suspension_rest_length = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_suspension_rest_length : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_suspension_rest_length : Void*
        addr = @@mb_get_suspension_rest_length
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_suspension_rest_length", 1740695150_i64)
        @@mb_get_suspension_rest_length = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_suspension_travel : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_suspension_travel : Void*
        addr = @@mb_set_suspension_travel
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_suspension_travel", 373806689_i64)
        @@mb_set_suspension_travel = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_suspension_travel : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_suspension_travel : Void*
        addr = @@mb_get_suspension_travel
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_suspension_travel", 1740695150_i64)
        @@mb_get_suspension_travel = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_suspension_stiffness : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_suspension_stiffness : Void*
        addr = @@mb_set_suspension_stiffness
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_suspension_stiffness", 373806689_i64)
        @@mb_set_suspension_stiffness = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_suspension_stiffness : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_suspension_stiffness : Void*
        addr = @@mb_get_suspension_stiffness
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_suspension_stiffness", 1740695150_i64)
        @@mb_get_suspension_stiffness = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_suspension_max_force : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_suspension_max_force : Void*
        addr = @@mb_set_suspension_max_force
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_suspension_max_force", 373806689_i64)
        @@mb_set_suspension_max_force = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_suspension_max_force : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_suspension_max_force : Void*
        addr = @@mb_get_suspension_max_force
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_suspension_max_force", 1740695150_i64)
        @@mb_get_suspension_max_force = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_damping_compression : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_damping_compression : Void*
        addr = @@mb_set_damping_compression
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_damping_compression", 373806689_i64)
        @@mb_set_damping_compression = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_damping_compression : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_damping_compression : Void*
        addr = @@mb_get_damping_compression
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_damping_compression", 1740695150_i64)
        @@mb_get_damping_compression = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_damping_relaxation : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_damping_relaxation : Void*
        addr = @@mb_set_damping_relaxation
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_damping_relaxation", 373806689_i64)
        @@mb_set_damping_relaxation = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_damping_relaxation : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_damping_relaxation : Void*
        addr = @@mb_get_damping_relaxation
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_damping_relaxation", 1740695150_i64)
        @@mb_get_damping_relaxation = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_use_as_traction : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_use_as_traction : Void*
        addr = @@mb_set_use_as_traction
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_use_as_traction", 2586408642_i64)
        @@mb_set_use_as_traction = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_used_as_traction : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_used_as_traction : Void*
        addr = @@mb_is_used_as_traction
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "is_used_as_traction", 36873697_i64)
        @@mb_is_used_as_traction = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_use_as_steering : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_use_as_steering : Void*
        addr = @@mb_set_use_as_steering
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_use_as_steering", 2586408642_i64)
        @@mb_set_use_as_steering = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_used_as_steering : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_used_as_steering : Void*
        addr = @@mb_is_used_as_steering
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "is_used_as_steering", 36873697_i64)
        @@mb_is_used_as_steering = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_friction_slip : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_friction_slip : Void*
        addr = @@mb_set_friction_slip
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_friction_slip", 373806689_i64)
        @@mb_set_friction_slip = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_friction_slip : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_friction_slip : Void*
        addr = @@mb_get_friction_slip
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_friction_slip", 1740695150_i64)
        @@mb_get_friction_slip = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_in_contact : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_in_contact : Void*
        addr = @@mb_is_in_contact
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "is_in_contact", 36873697_i64)
        @@mb_is_in_contact = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_contact_body : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_contact_body : Void*
        addr = @@mb_get_contact_body
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_contact_body", 151077316_i64)
        @@mb_get_contact_body = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_contact_point : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_contact_point : Void*
        addr = @@mb_get_contact_point
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_contact_point", 3360562783_i64)
        @@mb_get_contact_point = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_contact_normal : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_contact_normal : Void*
        addr = @@mb_get_contact_normal
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_contact_normal", 3360562783_i64)
        @@mb_get_contact_normal = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_roll_influence : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_roll_influence : Void*
        addr = @@mb_set_roll_influence
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_roll_influence", 373806689_i64)
        @@mb_set_roll_influence = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_roll_influence : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_roll_influence : Void*
        addr = @@mb_get_roll_influence
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_roll_influence", 1740695150_i64)
        @@mb_get_roll_influence = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_skidinfo : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_skidinfo : Void*
        addr = @@mb_get_skidinfo
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_skidinfo", 1740695150_i64)
        @@mb_get_skidinfo = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_rpm : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_rpm : Void*
        addr = @@mb_get_rpm
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_rpm", 1740695150_i64)
        @@mb_get_rpm = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_engine_force : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_engine_force : Void*
        addr = @@mb_set_engine_force
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_engine_force", 373806689_i64)
        @@mb_set_engine_force = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_engine_force : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_engine_force : Void*
        addr = @@mb_get_engine_force
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_engine_force", 1740695150_i64)
        @@mb_get_engine_force = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_brake : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_brake : Void*
        addr = @@mb_set_brake
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_brake", 373806689_i64)
        @@mb_set_brake = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_brake : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_brake : Void*
        addr = @@mb_get_brake
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_brake", 1740695150_i64)
        @@mb_get_brake = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_steering : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_steering : Void*
        addr = @@mb_set_steering
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "set_steering", 373806689_i64)
        @@mb_set_steering = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_steering : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_steering : Void*
        addr = @@mb_get_steering
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VehicleWheel3D", "get_steering", 1740695150_i64)
        @@mb_get_steering = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VehicleWheel3D < Godot::Node3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_radius(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_radius
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_radius() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_radius
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_suspension_rest_length(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_suspension_rest_length
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_suspension_rest_length() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_suspension_rest_length
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_suspension_travel(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_suspension_travel
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_suspension_travel() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_suspension_travel
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_suspension_stiffness(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_suspension_stiffness
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_suspension_stiffness() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_suspension_stiffness
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_suspension_max_force(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_suspension_max_force
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_suspension_max_force() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_suspension_max_force
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_damping_compression(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_damping_compression
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_damping_compression() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_damping_compression
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_damping_relaxation(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_damping_relaxation
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_damping_relaxation() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_damping_relaxation
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_use_as_traction(enable : Bool) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_use_as_traction
      val_0 = enable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_used_as_traction() : Bool
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_is_used_as_traction
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_used_as_traction`
    def is_used_as_traction?() : Bool
      is_used_as_traction()
    end
    # Predicate alias for `is_used_as_traction`
    def used_as_traction?() : Bool
      is_used_as_traction()
    end
    def set_use_as_steering(enable : Bool) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_use_as_steering
      val_0 = enable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_used_as_steering() : Bool
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_is_used_as_steering
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_used_as_steering`
    def is_used_as_steering?() : Bool
      is_used_as_steering()
    end
    # Predicate alias for `is_used_as_steering`
    def used_as_steering?() : Bool
      is_used_as_steering()
    end
    def set_friction_slip(length : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_friction_slip
      val_0 = length.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_friction_slip() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_friction_slip
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def is_in_contact() : Bool
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_is_in_contact
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_in_contact`
    def is_in_contact?() : Bool
      is_in_contact()
    end
    # Predicate alias for `is_in_contact`
    def in_contact?() : Bool
      is_in_contact()
    end
    def get_contact_body() : Node3D
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_contact_body
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Node3D)
    end
    # Nil-safe live accessor for `get_contact_body` (returns `nil` when null or freed)
    def get_contact_body?() : Node3D?
      get_contact_body().if_alive
    end
    # Nil-safe shorthand accessor for `get_contact_body?`
    def contact_body? : Node3D?
      get_contact_body?
    end
    def get_contact_point() : Vector3
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_contact_point
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    def get_contact_normal() : Vector3
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_contact_normal
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    def set_roll_influence(roll_influence : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_roll_influence
      val_0 = roll_influence.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_roll_influence() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_roll_influence
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_skidinfo() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_skidinfo
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_rpm() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_rpm
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_engine_force(engine_force : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_engine_force
      val_0 = engine_force.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_engine_force() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_engine_force
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_brake(brake : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_brake
      val_0 = brake.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_brake() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_brake
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_steering(steering : Float64) : Void
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_set_steering
      val_0 = steering.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_steering() : Float64
      mb = ::Godot::MethodBinds::VehicleWheel3D.mb_get_steering
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `engine_force` getter
    def engine_force
      get_engine_force
    end
    # Property `engine_force` setter
    def engine_force=(val : Number)
      set_engine_force(val.to_f64)
    end
    # Property `brake` getter
    def brake
      get_brake
    end
    # Property `brake` setter
    def brake=(val : Number)
      set_brake(val.to_f64)
    end
    # Property `steering` getter
    def steering
      get_steering
    end
    # Property `steering` setter
    def steering=(val : Number)
      set_steering(val.to_f64)
    end
    # Property `use_as_traction` getter
    def use_as_traction
      is_used_as_traction
    end
    def use_as_traction?
      use_as_traction
    end
    # Property `use_as_traction` setter
    def use_as_traction=(val)
      set_use_as_traction(val)
    end
    # Property `use_as_steering` getter
    def use_as_steering
      is_used_as_steering
    end
    def use_as_steering?
      use_as_steering
    end
    # Property `use_as_steering` setter
    def use_as_steering=(val)
      set_use_as_steering(val)
    end
    # Property `wheel_roll_influence` getter
    def wheel_roll_influence
      get_roll_influence
    end
    # Property `wheel_roll_influence` setter
    def wheel_roll_influence=(val : Number)
      set_roll_influence(val.to_f64)
    end
    # Property `wheel_radius` getter
    def wheel_radius
      get_radius
    end
    # Property `wheel_radius` setter
    def wheel_radius=(val : Number)
      set_radius(val.to_f64)
    end
    # Property `wheel_rest_length` getter
    def wheel_rest_length
      get_suspension_rest_length
    end
    # Property `wheel_rest_length` setter
    def wheel_rest_length=(val : Number)
      set_suspension_rest_length(val.to_f64)
    end
    # Property `wheel_friction_slip` getter
    def wheel_friction_slip
      get_friction_slip
    end
    # Property `wheel_friction_slip` setter
    def wheel_friction_slip=(val : Number)
      set_friction_slip(val.to_f64)
    end
    # Property `suspension_travel` getter
    def suspension_travel
      get_suspension_travel
    end
    # Property `suspension_travel` setter
    def suspension_travel=(val : Number)
      set_suspension_travel(val.to_f64)
    end
    # Property `suspension_stiffness` getter
    def suspension_stiffness
      get_suspension_stiffness
    end
    # Property `suspension_stiffness` setter
    def suspension_stiffness=(val : Number)
      set_suspension_stiffness(val.to_f64)
    end
    # Property `suspension_max_force` getter
    def suspension_max_force
      get_suspension_max_force
    end
    # Property `suspension_max_force` setter
    def suspension_max_force=(val : Number)
      set_suspension_max_force(val.to_f64)
    end
    # Property `damping_compression` getter
    def damping_compression
      get_damping_compression
    end
    # Property `damping_compression` setter
    def damping_compression=(val : Number)
      set_damping_compression(val.to_f64)
    end
    # Property `damping_relaxation` getter
    def damping_relaxation
      get_damping_relaxation
    end
    # Property `damping_relaxation` setter
    def damping_relaxation=(val : Number)
      set_damping_relaxation(val.to_f64)
    end
  end
  module MethodBinds
    module VideoStream
      @@mb_set_file : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_file : Void*
        addr = @@mb_set_file
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStream", "set_file", 83702148_i64)
        @@mb_set_file = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_file : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_file : Void*
        addr = @@mb_get_file
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStream", "get_file", 2841200299_i64)
        @@mb_get_file = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VideoStream < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_file(file : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VideoStream.mb_set_file
      str_0 = Bridge.make_string(file)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_file() : String
      godot_call_str("get_file")
    end
    # Property `file` getter
    def file
      get_file
    end
    # Property `file` setter
    def file=(val)
      set_file(val)
    end
  end
  module MethodBinds
    module VideoStreamPlayback
      @@mb_mix_audio : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_mix_audio : Void*
        addr = @@mb_mix_audio
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayback", "mix_audio", 93876830_i64)
        @@mb_mix_audio = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VideoStreamPlayback < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def mix_audio(num_frames : Int64, buffer : Godot::PackedFloat32Array | ::Array(Float32) = Godot::PackedFloat32Array.new, offset : Int64 = 0_i64) : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::VideoStreamPlayback.mb_mix_audio
      val_0 = num_frames.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      pba_1 = Bridge.make_packed_array(32, buffer)
      arg_1 = pba_1
      val_2 = offset.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(32, pba_1)
      end
    end
  end
  module MethodBinds
    module VideoStreamPlayer
      @@mb_set_stream : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_stream : Void*
        addr = @@mb_set_stream
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_stream", 2317102564_i64)
        @@mb_set_stream = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_stream : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_stream : Void*
        addr = @@mb_get_stream
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_stream", 438621487_i64)
        @@mb_get_stream = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_play : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_play : Void*
        addr = @@mb_play
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "play", 3218959716_i64)
        @@mb_play = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_stop : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_stop : Void*
        addr = @@mb_stop
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "stop", 3218959716_i64)
        @@mb_stop = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_playing : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_playing : Void*
        addr = @@mb_is_playing
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "is_playing", 36873697_i64)
        @@mb_is_playing = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_paused : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_paused : Void*
        addr = @@mb_set_paused
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_paused", 2586408642_i64)
        @@mb_set_paused = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_paused : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_paused : Void*
        addr = @@mb_is_paused
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "is_paused", 36873697_i64)
        @@mb_is_paused = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_loop : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_loop : Void*
        addr = @@mb_set_loop
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_loop", 2586408642_i64)
        @@mb_set_loop = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_loop : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_loop : Void*
        addr = @@mb_has_loop
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "has_loop", 36873697_i64)
        @@mb_has_loop = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_volume : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_volume : Void*
        addr = @@mb_set_volume
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_volume", 373806689_i64)
        @@mb_set_volume = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_volume : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_volume : Void*
        addr = @@mb_get_volume
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_volume", 1740695150_i64)
        @@mb_get_volume = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_volume_db : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_volume_db : Void*
        addr = @@mb_set_volume_db
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_volume_db", 373806689_i64)
        @@mb_set_volume_db = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_volume_db : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_volume_db : Void*
        addr = @@mb_get_volume_db
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_volume_db", 1740695150_i64)
        @@mb_get_volume_db = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_speed_scale : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_speed_scale : Void*
        addr = @@mb_set_speed_scale
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_speed_scale", 373806689_i64)
        @@mb_set_speed_scale = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_speed_scale : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_speed_scale : Void*
        addr = @@mb_get_speed_scale
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_speed_scale", 1740695150_i64)
        @@mb_get_speed_scale = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_audio_track : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_audio_track : Void*
        addr = @@mb_set_audio_track
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_audio_track", 1286410249_i64)
        @@mb_set_audio_track = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_audio_track : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_audio_track : Void*
        addr = @@mb_get_audio_track
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_audio_track", 3905245786_i64)
        @@mb_get_audio_track = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_stream_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_stream_name : Void*
        addr = @@mb_get_stream_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_stream_name", 201670096_i64)
        @@mb_get_stream_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_stream_length : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_stream_length : Void*
        addr = @@mb_get_stream_length
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_stream_length", 1740695150_i64)
        @@mb_get_stream_length = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_stream_position : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_stream_position : Void*
        addr = @@mb_set_stream_position
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_stream_position", 373806689_i64)
        @@mb_set_stream_position = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_stream_position : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_stream_position : Void*
        addr = @@mb_get_stream_position
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_stream_position", 1740695150_i64)
        @@mb_get_stream_position = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_autoplay : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_autoplay : Void*
        addr = @@mb_set_autoplay
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_autoplay", 2586408642_i64)
        @@mb_set_autoplay = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_autoplay : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_autoplay : Void*
        addr = @@mb_has_autoplay
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "has_autoplay", 36873697_i64)
        @@mb_has_autoplay = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_expand : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_expand : Void*
        addr = @@mb_set_expand
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_expand", 2586408642_i64)
        @@mb_set_expand = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_expand : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_expand : Void*
        addr = @@mb_has_expand
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "has_expand", 36873697_i64)
        @@mb_has_expand = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_buffering_msec : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_buffering_msec : Void*
        addr = @@mb_set_buffering_msec
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_buffering_msec", 1286410249_i64)
        @@mb_set_buffering_msec = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_buffering_msec : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_buffering_msec : Void*
        addr = @@mb_get_buffering_msec
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_buffering_msec", 3905245786_i64)
        @@mb_get_buffering_msec = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_bus : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_bus : Void*
        addr = @@mb_set_bus
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "set_bus", 3304788590_i64)
        @@mb_set_bus = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_bus : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_bus : Void*
        addr = @@mb_get_bus
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_bus", 2002593661_i64)
        @@mb_get_bus = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_video_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_video_texture : Void*
        addr = @@mb_get_video_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VideoStreamPlayer", "get_video_texture", 3635182373_i64)
        @@mb_get_video_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VideoStreamPlayer < Godot::Control
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_stream(stream : VideoStream?) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_stream
      arg_ptr_0 = stream ? stream.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_stream() : VideoStream
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_stream
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, VideoStream)
    end
    # Nil-safe live accessor for `get_stream` (returns `nil` when null or freed)
    def get_stream?() : VideoStream?
      get_stream().if_alive
    end
    # Nil-safe shorthand accessor for `get_stream?`
    def stream? : VideoStream?
      get_stream?
    end
    def play() : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_play
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def stop() : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_stop
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def is_playing() : Bool
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_is_playing
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_playing`
    def is_playing?() : Bool
      is_playing()
    end
    # Predicate alias for `is_playing`
    def playing?() : Bool
      is_playing()
    end
    def set_paused(paused : Bool) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_paused
      val_0 = paused
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_paused() : Bool
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_is_paused
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_paused`
    def is_paused?() : Bool
      is_paused()
    end
    # Predicate alias for `is_paused`
    def paused?() : Bool
      is_paused()
    end
    def set_loop(loop : Bool) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_loop
      val_0 = loop
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def has_loop() : Bool
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_has_loop
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `has_loop`
    def has_loop?() : Bool
      has_loop()
    end
    def set_volume(volume : Float64) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_volume
      val_0 = volume.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_volume() : Float64
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_volume
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_volume_db(db : Float64) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_volume_db
      val_0 = db.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_volume_db() : Float64
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_volume_db
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_speed_scale(speed_scale : Float64) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_speed_scale
      val_0 = speed_scale.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_speed_scale() : Float64
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_speed_scale
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_audio_track(track : Int64) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_audio_track
      val_0 = track.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_audio_track() : Int64
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_audio_track
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_stream_name() : String
      godot_call_str("get_stream_name")
    end
    def get_stream_length() : Float64
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_stream_length
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_stream_position(position : Float64) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_stream_position
      val_0 = position.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_stream_position() : Float64
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_stream_position
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_autoplay(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_autoplay
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def has_autoplay() : Bool
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_has_autoplay
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `has_autoplay`
    def has_autoplay?() : Bool
      has_autoplay()
    end
    def set_expand(enable : Bool) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_expand
      val_0 = enable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def has_expand() : Bool
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_has_expand
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `has_expand`
    def has_expand?() : Bool
      has_expand()
    end
    def set_buffering_msec(msec : Int64) : Void
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_buffering_msec
      val_0 = msec.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_buffering_msec() : Int64
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_buffering_msec
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_bus(bus : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_set_bus
      sn_0 = Bridge.make_string_name(bus)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_bus() : String
      godot_call_str("get_bus")
    end
    def get_video_texture() : Texture2D
      mb = ::Godot::MethodBinds::VideoStreamPlayer.mb_get_video_texture
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Texture2D)
    end
    # Nil-safe live accessor for `get_video_texture` (returns `nil` when null or freed)
    def get_video_texture?() : Texture2D?
      get_video_texture().if_alive
    end
    # Nil-safe shorthand accessor for `get_video_texture?`
    def video_texture? : Texture2D?
      get_video_texture?
    end
    # Property `audio_track` getter
    def audio_track
      get_audio_track
    end
    # Property `audio_track` setter
    def audio_track=(val : Int | Enum)
      set_audio_track(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `stream` getter
    def stream
      get_stream
    end
    # Property `stream` setter
    def stream=(val)
      set_stream(val)
    end
    # Property `volume_db` getter
    def volume_db
      get_volume_db
    end
    # Property `volume_db` setter
    def volume_db=(val : Number)
      set_volume_db(val.to_f64)
    end
    # Property `volume` getter
    def volume
      get_volume
    end
    # Property `volume` setter
    def volume=(val : Number)
      set_volume(val.to_f64)
    end
    # Property `speed_scale` getter
    def speed_scale
      get_speed_scale
    end
    # Property `speed_scale` setter
    def speed_scale=(val : Number)
      set_speed_scale(val.to_f64)
    end
    # Property `autoplay` getter
    def autoplay
      has_autoplay
    end
    def autoplay?
      autoplay
    end
    # Property `autoplay` setter
    def autoplay=(val)
      set_autoplay(val)
    end
    # Property `paused` getter
    def paused
      is_paused
    end
    # Property `paused` setter
    def paused=(val)
      set_paused(val)
    end
    # Property `expand` getter
    def expand
      has_expand
    end
    def expand?
      expand
    end
    # Property `expand` setter
    def expand=(val)
      set_expand(val)
    end
    # Property `loop` getter
    def loop
      has_loop
    end
    def loop?
      loop
    end
    # Property `loop` setter
    def loop=(val)
      set_loop(val)
    end
    # Property `buffering_msec` getter
    def buffering_msec
      get_buffering_msec
    end
    # Property `buffering_msec` setter
    def buffering_msec=(val : Int | Enum)
      set_buffering_msec(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `stream_position` getter
    def stream_position
      get_stream_position
    end
    # Property `stream_position` setter
    def stream_position=(val : Number)
      set_stream_position(val.to_f64)
    end
    # Property `bus` getter
    def bus
      get_bus
    end
    # Property `bus` setter
    def bus=(val)
      set_bus(val)
    end
    godot_signal finished
  end
  class VideoStreamTheora < Godot::VideoStream
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module ViewportTexture
      @@mb_set_viewport_path_in_scene : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_viewport_path_in_scene : Void*
        addr = @@mb_set_viewport_path_in_scene
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ViewportTexture", "set_viewport_path_in_scene", 1348162250_i64)
        @@mb_set_viewport_path_in_scene = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_viewport_path_in_scene : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_viewport_path_in_scene : Void*
        addr = @@mb_get_viewport_path_in_scene
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ViewportTexture", "get_viewport_path_in_scene", 4075236667_i64)
        @@mb_get_viewport_path_in_scene = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class ViewportTexture < Godot::Texture2D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_viewport_path_in_scene(path : NodePath | String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::ViewportTexture.mb_set_viewport_path_in_scene
      np_0 = Bridge.make_nodepath(path.to_s)
      arg_0 = np_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_nodepath(np_0)
      end
    end
    def get_viewport_path_in_scene() : NodePath
      NodePath.new(godot_call_str("get_viewport_path_in_scene"))
    end
    # Property `viewport_path` getter
    def viewport_path
      get_viewport_path_in_scene
    end
    # Property `viewport_path` setter
    def viewport_path=(val)
      set_viewport_path_in_scene(val)
    end
  end
  module MethodBinds
    module VirtualJoystick
      @@mb_set_joystick_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_joystick_mode : Void*
        addr = @@mb_set_joystick_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_joystick_mode", 1316760817_i64)
        @@mb_set_joystick_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_joystick_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_joystick_mode : Void*
        addr = @@mb_get_joystick_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_joystick_mode", 2694680530_i64)
        @@mb_get_joystick_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_joystick_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_joystick_size : Void*
        addr = @@mb_set_joystick_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_joystick_size", 373806689_i64)
        @@mb_set_joystick_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_joystick_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_joystick_size : Void*
        addr = @@mb_get_joystick_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_joystick_size", 1740695150_i64)
        @@mb_get_joystick_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_tip_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_tip_size : Void*
        addr = @@mb_set_tip_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_tip_size", 373806689_i64)
        @@mb_set_tip_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_tip_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_tip_size : Void*
        addr = @@mb_get_tip_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_tip_size", 1740695150_i64)
        @@mb_get_tip_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_deadzone_ratio : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_deadzone_ratio : Void*
        addr = @@mb_set_deadzone_ratio
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_deadzone_ratio", 373806689_i64)
        @@mb_set_deadzone_ratio = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_deadzone_ratio : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_deadzone_ratio : Void*
        addr = @@mb_get_deadzone_ratio
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_deadzone_ratio", 1740695150_i64)
        @@mb_get_deadzone_ratio = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_clampzone_ratio : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_clampzone_ratio : Void*
        addr = @@mb_set_clampzone_ratio
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_clampzone_ratio", 373806689_i64)
        @@mb_set_clampzone_ratio = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_clampzone_ratio : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_clampzone_ratio : Void*
        addr = @@mb_get_clampzone_ratio
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_clampzone_ratio", 1740695150_i64)
        @@mb_get_clampzone_ratio = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_initial_offset_ratio : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_initial_offset_ratio : Void*
        addr = @@mb_set_initial_offset_ratio
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_initial_offset_ratio", 743155724_i64)
        @@mb_set_initial_offset_ratio = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_initial_offset_ratio : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_initial_offset_ratio : Void*
        addr = @@mb_get_initial_offset_ratio
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_initial_offset_ratio", 3341600327_i64)
        @@mb_get_initial_offset_ratio = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_action_left : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_action_left : Void*
        addr = @@mb_set_action_left
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_action_left", 3304788590_i64)
        @@mb_set_action_left = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_action_left : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_action_left : Void*
        addr = @@mb_get_action_left
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_action_left", 2002593661_i64)
        @@mb_get_action_left = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_action_right : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_action_right : Void*
        addr = @@mb_set_action_right
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_action_right", 3304788590_i64)
        @@mb_set_action_right = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_action_right : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_action_right : Void*
        addr = @@mb_get_action_right
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_action_right", 2002593661_i64)
        @@mb_get_action_right = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_action_up : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_action_up : Void*
        addr = @@mb_set_action_up
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_action_up", 3304788590_i64)
        @@mb_set_action_up = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_action_up : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_action_up : Void*
        addr = @@mb_get_action_up
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_action_up", 2002593661_i64)
        @@mb_get_action_up = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_action_down : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_action_down : Void*
        addr = @@mb_set_action_down
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_action_down", 3304788590_i64)
        @@mb_set_action_down = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_action_down : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_action_down : Void*
        addr = @@mb_get_action_down
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_action_down", 2002593661_i64)
        @@mb_get_action_down = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_visibility_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_visibility_mode : Void*
        addr = @@mb_set_visibility_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "set_visibility_mode", 2638298545_i64)
        @@mb_set_visibility_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_visibility_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_visibility_mode : Void*
        addr = @@mb_get_visibility_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VirtualJoystick", "get_visibility_mode", 3530872950_i64)
        @@mb_get_visibility_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VirtualJoystick < Godot::Control
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum JoystickMode : Int64
      JoystickFixed = 0_i64
      JoystickDynamic = 1_i64
      JoystickFollowing = 2_i64
    end
    enum VisibilityMode : Int64
      VisibilityAlways = 0_i64
      VisibilityWhenTouched = 1_i64
    end
    def set_joystick_mode(mode : JoystickMode | Int) : Void
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_joystick_mode
      val_0 = mode.is_a?(Int) ? mode.to_i64 : mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_joystick_mode() : JoystickMode
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_get_joystick_mode
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, JoystickMode)
    end
    def set_joystick_size(size : Float64) : Void
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_joystick_size
      val_0 = size.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_joystick_size() : Float64
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_get_joystick_size
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_tip_size(size : Float64) : Void
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_tip_size
      val_0 = size.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_tip_size() : Float64
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_get_tip_size
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_deadzone_ratio(ratio : Float64) : Void
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_deadzone_ratio
      val_0 = ratio.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_deadzone_ratio() : Float64
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_get_deadzone_ratio
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_clampzone_ratio(ratio : Float64) : Void
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_clampzone_ratio
      val_0 = ratio.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_clampzone_ratio() : Float64
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_get_clampzone_ratio
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_initial_offset_ratio(ratio : Vector2) : Void
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_initial_offset_ratio
      val_0 = ratio
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_initial_offset_ratio() : Vector2
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_get_initial_offset_ratio
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector2)
    end
    def set_action_left(action : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_action_left
      sn_0 = Bridge.make_string_name(action)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_action_left() : String
      godot_call_str("get_action_left")
    end
    def set_action_right(action : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_action_right
      sn_0 = Bridge.make_string_name(action)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_action_right() : String
      godot_call_str("get_action_right")
    end
    def set_action_up(action : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_action_up
      sn_0 = Bridge.make_string_name(action)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_action_up() : String
      godot_call_str("get_action_up")
    end
    def set_action_down(action : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_action_down
      sn_0 = Bridge.make_string_name(action)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_action_down() : String
      godot_call_str("get_action_down")
    end
    def set_visibility_mode(mode : VisibilityMode | Int) : Void
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_set_visibility_mode
      val_0 = mode.is_a?(Int) ? mode.to_i64 : mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_visibility_mode() : VisibilityMode
      mb = ::Godot::MethodBinds::VirtualJoystick.mb_get_visibility_mode
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, VisibilityMode)
    end
    # Property `joystick_mode` getter
    def joystick_mode
      get_joystick_mode
    end
    # Property `joystick_mode` setter
    def joystick_mode=(val : Int | Enum)
      set_joystick_mode(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `joystick_size` getter
    def joystick_size
      get_joystick_size
    end
    # Property `joystick_size` setter
    def joystick_size=(val : Number)
      set_joystick_size(val.to_f64)
    end
    # Property `tip_size` getter
    def tip_size
      get_tip_size
    end
    # Property `tip_size` setter
    def tip_size=(val : Number)
      set_tip_size(val.to_f64)
    end
    # Property `deadzone_ratio` getter
    def deadzone_ratio
      get_deadzone_ratio
    end
    # Property `deadzone_ratio` setter
    def deadzone_ratio=(val : Number)
      set_deadzone_ratio(val.to_f64)
    end
    # Property `clampzone_ratio` getter
    def clampzone_ratio
      get_clampzone_ratio
    end
    # Property `clampzone_ratio` setter
    def clampzone_ratio=(val : Number)
      set_clampzone_ratio(val.to_f64)
    end
    # Property `initial_offset_ratio` getter
    def initial_offset_ratio
      get_initial_offset_ratio
    end
    # Property `initial_offset_ratio` setter
    def initial_offset_ratio=(val)
      set_initial_offset_ratio(val)
    end
    # Property `action_left` getter
    def action_left
      get_action_left
    end
    # Property `action_left` setter
    def action_left=(val)
      set_action_left(val)
    end
    # Property `action_right` getter
    def action_right
      get_action_right
    end
    # Property `action_right` setter
    def action_right=(val)
      set_action_right(val)
    end
    # Property `action_up` getter
    def action_up
      get_action_up
    end
    # Property `action_up` setter
    def action_up=(val)
      set_action_up(val)
    end
    # Property `action_down` getter
    def action_down
      get_action_down
    end
    # Property `action_down` setter
    def action_down=(val)
      set_action_down(val)
    end
    # Property `visibility_mode` getter
    def visibility_mode
      get_visibility_mode
    end
    # Property `visibility_mode` setter
    def visibility_mode=(val : Int | Enum)
      set_visibility_mode(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    godot_signal pressed
    godot_signal tapped
    godot_signal released, Vector2
    godot_signal flicked, Vector2
    godot_signal flick_canceled
  end
  module MethodBinds
    module VisibleOnScreenNotifier2D
      @@mb_set_rect : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_rect : Void*
        addr = @@mb_set_rect
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenNotifier2D", "set_rect", 2046264180_i64)
        @@mb_set_rect = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_rect : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_rect : Void*
        addr = @@mb_get_rect
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenNotifier2D", "get_rect", 1639390495_i64)
        @@mb_get_rect = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_show_rect : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_show_rect : Void*
        addr = @@mb_set_show_rect
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenNotifier2D", "set_show_rect", 2586408642_i64)
        @@mb_set_show_rect = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_showing_rect : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_showing_rect : Void*
        addr = @@mb_is_showing_rect
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenNotifier2D", "is_showing_rect", 36873697_i64)
        @@mb_is_showing_rect = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_on_screen : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_on_screen : Void*
        addr = @@mb_is_on_screen
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenNotifier2D", "is_on_screen", 36873697_i64)
        @@mb_is_on_screen = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisibleOnScreenNotifier2D < Godot::Node2D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_rect(rect : Rect2) : Void
      mb = ::Godot::MethodBinds::VisibleOnScreenNotifier2D.mb_set_rect
      val_0 = rect
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_rect() : Rect2
      mb = ::Godot::MethodBinds::VisibleOnScreenNotifier2D.mb_get_rect
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Rect2)
    end
    def set_show_rect(show_rect : Bool) : Void
      mb = ::Godot::MethodBinds::VisibleOnScreenNotifier2D.mb_set_show_rect
      val_0 = show_rect
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_showing_rect() : Bool
      mb = ::Godot::MethodBinds::VisibleOnScreenNotifier2D.mb_is_showing_rect
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_showing_rect`
    def is_showing_rect?() : Bool
      is_showing_rect()
    end
    # Predicate alias for `is_showing_rect`
    def showing_rect?() : Bool
      is_showing_rect()
    end
    def is_on_screen() : Bool
      mb = ::Godot::MethodBinds::VisibleOnScreenNotifier2D.mb_is_on_screen
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_on_screen`
    def is_on_screen?() : Bool
      is_on_screen()
    end
    # Predicate alias for `is_on_screen`
    def on_screen?() : Bool
      is_on_screen()
    end
    # Property `rect` getter
    def rect
      get_rect
    end
    # Property `rect` setter
    def rect=(val)
      set_rect(val)
    end
    # Property `show_rect` getter
    def show_rect
      is_showing_rect
    end
    def show_rect?
      show_rect
    end
    # Property `show_rect` setter
    def show_rect=(val)
      set_show_rect(val)
    end
    godot_signal screen_entered
    godot_signal screen_exited
  end
  module MethodBinds
    module VisibleOnScreenEnabler2D
      @@mb_set_enable_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_enable_mode : Void*
        addr = @@mb_set_enable_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler2D", "set_enable_mode", 2961788752_i64)
        @@mb_set_enable_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_enable_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_enable_mode : Void*
        addr = @@mb_get_enable_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler2D", "get_enable_mode", 2650445576_i64)
        @@mb_get_enable_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_enable_node_path : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_enable_node_path : Void*
        addr = @@mb_set_enable_node_path
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler2D", "set_enable_node_path", 1348162250_i64)
        @@mb_set_enable_node_path = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_enable_node_path : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_enable_node_path : Void*
        addr = @@mb_get_enable_node_path
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler2D", "get_enable_node_path", 277076166_i64)
        @@mb_get_enable_node_path = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisibleOnScreenEnabler2D < Godot::VisibleOnScreenNotifier2D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum EnableMode : Int64
      EnableModeInherit = 0_i64
      EnableModeAlways = 1_i64
      EnableModeWhenPaused = 2_i64
    end
    def set_enable_mode(mode : EnableMode | Int) : Void
      mb = ::Godot::MethodBinds::VisibleOnScreenEnabler2D.mb_set_enable_mode
      val_0 = mode.is_a?(Int) ? mode.to_i64 : mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_enable_mode() : EnableMode
      mb = ::Godot::MethodBinds::VisibleOnScreenEnabler2D.mb_get_enable_mode
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, EnableMode)
    end
    def set_enable_node_path(path : NodePath | String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisibleOnScreenEnabler2D.mb_set_enable_node_path
      np_0 = Bridge.make_nodepath(path.to_s)
      arg_0 = np_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_nodepath(np_0)
      end
    end
    def get_enable_node_path() : NodePath
      NodePath.new(godot_call_str("get_enable_node_path"))
    end
    # Property `enable_mode` getter
    def enable_mode
      get_enable_mode
    end
    # Property `enable_mode` setter
    def enable_mode=(val : Int | Enum)
      set_enable_mode(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `enable_node_path` getter
    def enable_node_path
      get_enable_node_path
    end
    # Property `enable_node_path` setter
    def enable_node_path=(val)
      set_enable_node_path(val)
    end
  end
  module MethodBinds
    module VisibleOnScreenNotifier3D
      @@mb_set_aabb : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_aabb : Void*
        addr = @@mb_set_aabb
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenNotifier3D", "set_aabb", 259215842_i64)
        @@mb_set_aabb = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_on_screen : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_on_screen : Void*
        addr = @@mb_is_on_screen
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenNotifier3D", "is_on_screen", 36873697_i64)
        @@mb_is_on_screen = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisibleOnScreenNotifier3D < Godot::VisualInstance3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_aabb(rect : AABB) : Void
      mb = ::Godot::MethodBinds::VisibleOnScreenNotifier3D.mb_set_aabb
      val_0 = rect
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_on_screen() : Bool
      mb = ::Godot::MethodBinds::VisibleOnScreenNotifier3D.mb_is_on_screen
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_on_screen`
    def is_on_screen?() : Bool
      is_on_screen()
    end
    # Predicate alias for `is_on_screen`
    def on_screen?() : Bool
      is_on_screen()
    end
    # Property `aabb` getter
    def aabb
      get_aabb
    end
    # Property `aabb` setter
    def aabb=(val)
      set_aabb(val)
    end
    godot_signal screen_entered
    godot_signal screen_exited
  end
  module MethodBinds
    module VisibleOnScreenEnabler3D
      @@mb_set_enable_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_enable_mode : Void*
        addr = @@mb_set_enable_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler3D", "set_enable_mode", 320303646_i64)
        @@mb_set_enable_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_enable_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_enable_mode : Void*
        addr = @@mb_get_enable_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler3D", "get_enable_mode", 3352990031_i64)
        @@mb_get_enable_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_enable_node_path : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_enable_node_path : Void*
        addr = @@mb_set_enable_node_path
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler3D", "set_enable_node_path", 1348162250_i64)
        @@mb_set_enable_node_path = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_enable_node_path : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_enable_node_path : Void*
        addr = @@mb_get_enable_node_path
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisibleOnScreenEnabler3D", "get_enable_node_path", 277076166_i64)
        @@mb_get_enable_node_path = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisibleOnScreenEnabler3D < Godot::VisibleOnScreenNotifier3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum EnableMode : Int64
      EnableModeInherit = 0_i64
      EnableModeAlways = 1_i64
      EnableModeWhenPaused = 2_i64
    end
    def set_enable_mode(mode : EnableMode | Int) : Void
      mb = ::Godot::MethodBinds::VisibleOnScreenEnabler3D.mb_set_enable_mode
      val_0 = mode.is_a?(Int) ? mode.to_i64 : mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_enable_mode() : EnableMode
      mb = ::Godot::MethodBinds::VisibleOnScreenEnabler3D.mb_get_enable_mode
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, EnableMode)
    end
    def set_enable_node_path(path : NodePath | String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisibleOnScreenEnabler3D.mb_set_enable_node_path
      np_0 = Bridge.make_nodepath(path.to_s)
      arg_0 = np_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_nodepath(np_0)
      end
    end
    def get_enable_node_path() : NodePath
      NodePath.new(godot_call_str("get_enable_node_path"))
    end
    # Property `enable_mode` getter
    def enable_mode
      get_enable_mode
    end
    # Property `enable_mode` setter
    def enable_mode=(val : Int | Enum)
      set_enable_mode(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `enable_node_path` getter
    def enable_node_path
      get_enable_node_path
    end
    # Property `enable_node_path` setter
    def enable_node_path=(val)
      set_enable_node_path(val)
    end
  end
  module MethodBinds
    module VisualShader
      @@mb_set_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_mode : Void*
        addr = @@mb_set_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "set_mode", 3978014962_i64)
        @@mb_set_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_node : Void*
        addr = @@mb_add_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "add_node", 1560769431_i64)
        @@mb_add_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node : Void*
        addr = @@mb_get_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "get_node", 3784670312_i64)
        @@mb_get_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_node_position : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_node_position : Void*
        addr = @@mb_set_node_position
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "set_node_position", 2726660721_i64)
        @@mb_set_node_position = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_position : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_position : Void*
        addr = @@mb_get_node_position
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "get_node_position", 2175036082_i64)
        @@mb_get_node_position = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_list : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_list : Void*
        addr = @@mb_get_node_list
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "get_node_list", 2370592410_i64)
        @@mb_get_node_list = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_valid_node_id : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_valid_node_id : Void*
        addr = @@mb_get_valid_node_id
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "get_valid_node_id", 629467342_i64)
        @@mb_get_valid_node_id = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_node : Void*
        addr = @@mb_remove_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "remove_node", 844050912_i64)
        @@mb_remove_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_replace_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_replace_node : Void*
        addr = @@mb_replace_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "replace_node", 3144735253_i64)
        @@mb_replace_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_node_connection : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_node_connection : Void*
        addr = @@mb_is_node_connection
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "is_node_connection", 3922381898_i64)
        @@mb_is_node_connection = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_can_connect_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_can_connect_nodes : Void*
        addr = @@mb_can_connect_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "can_connect_nodes", 3922381898_i64)
        @@mb_can_connect_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_connect_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_connect_nodes : Void*
        addr = @@mb_connect_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "connect_nodes", 3081049573_i64)
        @@mb_connect_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_disconnect_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_disconnect_nodes : Void*
        addr = @@mb_disconnect_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "disconnect_nodes", 2268060358_i64)
        @@mb_disconnect_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_connect_nodes_forced : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_connect_nodes_forced : Void*
        addr = @@mb_connect_nodes_forced
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "connect_nodes_forced", 2268060358_i64)
        @@mb_connect_nodes_forced = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_connections : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_connections : Void*
        addr = @@mb_get_node_connections
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "get_node_connections", 1441964831_i64)
        @@mb_get_node_connections = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_attach_node_to_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_attach_node_to_frame : Void*
        addr = @@mb_attach_node_to_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "attach_node_to_frame", 2479945279_i64)
        @@mb_attach_node_to_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_detach_node_from_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_detach_node_from_frame : Void*
        addr = @@mb_detach_node_from_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "detach_node_from_frame", 844050912_i64)
        @@mb_detach_node_from_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_varying : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_varying : Void*
        addr = @@mb_add_varying
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "add_varying", 2084110726_i64)
        @@mb_add_varying = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_varying : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_varying : Void*
        addr = @@mb_remove_varying
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "remove_varying", 83702148_i64)
        @@mb_remove_varying = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_varying : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_varying : Void*
        addr = @@mb_has_varying
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "has_varying", 3927539163_i64)
        @@mb_has_varying = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_graph_offset : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_graph_offset : Void*
        addr = @@mb_set_graph_offset
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "set_graph_offset", 743155724_i64)
        @@mb_set_graph_offset = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_graph_offset : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_graph_offset : Void*
        addr = @@mb_get_graph_offset
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShader", "get_graph_offset", 3341600327_i64)
        @@mb_get_graph_offset = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShader < Godot::Shader
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Type : Int64
      TypeVertex = 0_i64
      TypeFragment = 1_i64
      TypeLight = 2_i64
      TypeStart = 3_i64
      TypeProcess = 4_i64
      TypeCollide = 5_i64
      TypeStartCustom = 6_i64
      TypeProcessCustom = 7_i64
      TypeSky = 8_i64
      TypeFog = 9_i64
      TypeTextureBlit = 10_i64
      TypeMax = 11_i64
    end
    enum VaryingMode : Int64
      VaryingModeVertexToFragLight = 0_i64
      VaryingModeFragToLight = 1_i64
      VaryingModeMax = 2_i64
    end
    enum VaryingType : Int64
      VaryingTypeFloat = 0_i64
      VaryingTypeInt = 1_i64
      VaryingTypeUint = 2_i64
      VaryingTypeVector2d = 3_i64
      VaryingTypeVector3d = 4_i64
      VaryingTypeVector4d = 5_i64
      VaryingTypeBoolean = 6_i64
      VaryingTypeTransform = 7_i64
      VaryingTypeMax = 8_i64
    end
    NODE_ID_INVALID = -1_i64
    NODE_ID_OUTPUT = 0_i64

    def set_mode(mode : Godot::Shader::Mode | Int) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_set_mode
      val_0 = mode.is_a?(Int) ? mode.to_i64 : mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def add_node(get_type : Type | Int, node : VisualShaderNode?, position : Vector2, id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_add_node
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      arg_ptr_1 = node ? node.live_pointer : Pointer(Void).null
      arg_1 = pointerof(arg_ptr_1).as(Void*)
      val_2 = position
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = id.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_node(get_type : Type | Int, id : Int64) : VisualShaderNode
      mb = ::Godot::MethodBinds::VisualShader.mb_get_node
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), VisualShaderNode)
    end
    # Nil-safe live accessor for `get_node` (returns `nil` when null or freed)
    def get_node?(get_type : Type | Int, id : Int64) : VisualShaderNode?
      get_node(get_type, id).if_alive
    end
    def set_node_position(get_type : Type | Int, id : Int64, position : Vector2) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_set_node_position
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = position
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_node_position(get_type : Type | Int, id : Int64) : Vector2
      mb = ::Godot::MethodBinds::VisualShader.mb_get_node_position
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_val(mb, @pointer, args.to_unsafe.as(Void**), Vector2)
    end
    def get_node_list(get_type : Type | Int) : Godot::PackedInt32Array
      mb = ::Godot::MethodBinds::VisualShader.mb_get_node_list
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(30, ret_buf.to_unsafe.as(Void*), Godot::PackedInt32Array, destroy: true)
    end
    def get_valid_node_id(get_type : Type | Int) : Int64
      mb = ::Godot::MethodBinds::VisualShader.mb_get_valid_node_id
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def remove_node(get_type : Type | Int, id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_remove_node
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def replace_node(get_type : Type | Int, id : Int64, new_class : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShader.mb_replace_node
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      sn_2 = Bridge.make_string_name(new_class)
      arg_2 = sn_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_2)
      end
    end
    def is_node_connection(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      mb = ::Godot::MethodBinds::VisualShader.mb_is_node_connection
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_node.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = from_port.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_node.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      val_4 = to_port.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `is_node_connection`
    def is_node_connection?(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      is_node_connection(get_type, from_node, from_port, to_node, to_port)
    end
    # Predicate alias for `is_node_connection`
    def node_connection?(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      is_node_connection(get_type, from_node, from_port, to_node, to_port)
    end
    def can_connect_nodes(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      mb = ::Godot::MethodBinds::VisualShader.mb_can_connect_nodes
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_node.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = from_port.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_node.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      val_4 = to_port.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `can_connect_nodes`
    def can_connect_nodes?(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      can_connect_nodes(get_type, from_node, from_port, to_node, to_port)
    end
    def connect_nodes(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Godot::Error
      mb = ::Godot::MethodBinds::VisualShader.mb_connect_nodes
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_node.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = from_port.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_node.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      val_4 = to_port.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
    end
    def disconnect_nodes(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_disconnect_nodes
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_node.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = from_port.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_node.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      val_4 = to_port.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def connect_nodes_forced(get_type : Type | Int, from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_connect_nodes_forced
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_node.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = from_port.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_node.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      val_4 = to_port.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_node_connections(get_type : Type | Int) : Godot::GodotArray(Godot::Dictionary)
      mb = ::Godot::MethodBinds::VisualShader.mb_get_node_connections
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Dictionary, destroy: true)
    end
    def attach_node_to_frame(get_type : Type | Int, id : Int64, frame : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_attach_node_to_frame
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = frame.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def detach_node_from_frame(get_type : Type | Int, id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_detach_node_from_frame
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def add_varying(name : String, mode : VaryingMode | Int, get_type : VaryingType | Int) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShader.mb_add_varying
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      val_1 = mode.is_a?(Int) ? mode.to_i64 : mode.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def remove_varying(name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShader.mb_remove_varying
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def has_varying(name : String) : Bool
      if @destroyed
        _on_dead_engine_access!
        return false
      elsif @pointer.null?
        return false
      end
      begin
      mb = ::Godot::MethodBinds::VisualShader.mb_has_varying
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    # Predicate alias for `has_varying`
    def has_varying?(name : String) : Bool
      has_varying(name)
    end
    def set_graph_offset(offset : Vector2) : Void
      mb = ::Godot::MethodBinds::VisualShader.mb_set_graph_offset
      val_0 = offset
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_graph_offset() : Vector2
      mb = ::Godot::MethodBinds::VisualShader.mb_get_graph_offset
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector2)
    end
    # Property `graph_offset` getter
    def graph_offset
      get_graph_offset
    end
    # Property `graph_offset` setter
    def graph_offset=(val)
      set_graph_offset(val)
    end
  end
  module MethodBinds
    module VisualShaderGroup
      @@mb_set_group_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_group_name : Void*
        addr = @@mb_set_group_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_group_name", 83702148_i64)
        @@mb_set_group_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_group_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_group_name : Void*
        addr = @@mb_get_group_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_group_name", 201670096_i64)
        @@mb_get_group_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_insert_input_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_insert_input_port : Void*
        addr = @@mb_insert_input_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "insert_input_port", 3880595796_i64)
        @@mb_insert_input_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_input_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_input_port : Void*
        addr = @@mb_remove_input_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "remove_input_port", 1286410249_i64)
        @@mb_remove_input_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_move_input_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_move_input_port : Void*
        addr = @@mb_move_input_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "move_input_port", 3937882851_i64)
        @@mb_move_input_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_input_port_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_input_port_name : Void*
        addr = @@mb_set_input_port_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_input_port_name", 501894301_i64)
        @@mb_set_input_port_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_input_port_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_input_port_type : Void*
        addr = @@mb_set_input_port_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_input_port_type", 1959648900_i64)
        @@mb_set_input_port_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_input_port_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_input_port_count : Void*
        addr = @@mb_set_input_port_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_input_port_count", 1286410249_i64)
        @@mb_set_input_port_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_port_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_port_count : Void*
        addr = @@mb_get_input_port_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_input_port_count", 3905245786_i64)
        @@mb_get_input_port_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_port_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_port_name : Void*
        addr = @@mb_get_input_port_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_input_port_name", 844755477_i64)
        @@mb_get_input_port_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_port_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_port_type : Void*
        addr = @@mb_get_input_port_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_input_port_type", 4102573379_i64)
        @@mb_get_input_port_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_insert_output_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_insert_output_port : Void*
        addr = @@mb_insert_output_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "insert_output_port", 3880595796_i64)
        @@mb_insert_output_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_output_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_output_port : Void*
        addr = @@mb_remove_output_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "remove_output_port", 1286410249_i64)
        @@mb_remove_output_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_move_output_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_move_output_port : Void*
        addr = @@mb_move_output_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "move_output_port", 3937882851_i64)
        @@mb_move_output_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_output_port_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_output_port_name : Void*
        addr = @@mb_set_output_port_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_output_port_name", 501894301_i64)
        @@mb_set_output_port_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_output_port_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_output_port_type : Void*
        addr = @@mb_set_output_port_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_output_port_type", 1959648900_i64)
        @@mb_set_output_port_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_output_port_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_output_port_count : Void*
        addr = @@mb_set_output_port_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_output_port_count", 1286410249_i64)
        @@mb_set_output_port_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_output_port_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_output_port_count : Void*
        addr = @@mb_get_output_port_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_output_port_count", 3905245786_i64)
        @@mb_get_output_port_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_output_port_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_output_port_name : Void*
        addr = @@mb_get_output_port_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_output_port_name", 844755477_i64)
        @@mb_get_output_port_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_output_port_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_output_port_type : Void*
        addr = @@mb_get_output_port_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_output_port_type", 4102573379_i64)
        @@mb_get_output_port_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_node : Void*
        addr = @@mb_add_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "add_node", 3625527446_i64)
        @@mb_add_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node : Void*
        addr = @@mb_get_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_node", 1177927464_i64)
        @@mb_get_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_node_position : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_node_position : Void*
        addr = @@mb_set_node_position
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "set_node_position", 163021252_i64)
        @@mb_set_node_position = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_position : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_position : Void*
        addr = @@mb_get_node_position
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_node_position", 2299179447_i64)
        @@mb_get_node_position = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_list : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_list : Void*
        addr = @@mb_get_node_list
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_node_list", 1930428628_i64)
        @@mb_get_node_list = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_valid_node_id : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_valid_node_id : Void*
        addr = @@mb_get_valid_node_id
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_valid_node_id", 3905245786_i64)
        @@mb_get_valid_node_id = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_node : Void*
        addr = @@mb_remove_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "remove_node", 1286410249_i64)
        @@mb_remove_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_replace_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_replace_node : Void*
        addr = @@mb_replace_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "replace_node", 3780747571_i64)
        @@mb_replace_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_node_connection : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_node_connection : Void*
        addr = @@mb_is_node_connection
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "is_node_connection", 1701679529_i64)
        @@mb_is_node_connection = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_can_connect_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_can_connect_nodes : Void*
        addr = @@mb_can_connect_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "can_connect_nodes", 1701679529_i64)
        @@mb_can_connect_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_connect_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_connect_nodes : Void*
        addr = @@mb_connect_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "connect_nodes", 3684568301_i64)
        @@mb_connect_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_disconnect_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_disconnect_nodes : Void*
        addr = @@mb_disconnect_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "disconnect_nodes", 4275841770_i64)
        @@mb_disconnect_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_connect_nodes_forced : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_connect_nodes_forced : Void*
        addr = @@mb_connect_nodes_forced
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "connect_nodes_forced", 4275841770_i64)
        @@mb_connect_nodes_forced = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_connections : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_connections : Void*
        addr = @@mb_get_node_connections
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "get_node_connections", 3995934104_i64)
        @@mb_get_node_connections = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_attach_node_to_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_attach_node_to_frame : Void*
        addr = @@mb_attach_node_to_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "attach_node_to_frame", 3937882851_i64)
        @@mb_attach_node_to_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_detach_node_from_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_detach_node_from_frame : Void*
        addr = @@mb_detach_node_from_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderGroup", "detach_node_from_frame", 1286410249_i64)
        @@mb_detach_node_from_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderGroup < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_group_name(name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_group_name
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_group_name() : String
      godot_call_str("get_group_name")
    end
    def insert_input_port(id : Int64, get_type : Godot::VisualShaderNode::PortType | Int, name : String) : String
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(name)
      arg_2 = str_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_call_str("insert_input_port", id, get_type, name)
    ensure
      Bridge.free_string(str_2)
    end
    def remove_input_port(id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_remove_input_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def move_input_port(from : Int64, to : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_move_input_port
      val_0 = from.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = to.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_input_port_name(id : Int64, name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_input_port_name
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(name)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_1)
      end
    end
    def set_input_port_type(id : Int64, get_type : Godot::VisualShaderNode::PortType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_input_port_type
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_input_port_count(count : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_input_port_count
      val_0 = count.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_input_port_count() : Int64
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_input_port_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_input_port_name(id : Int64) : String
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_call_str("get_input_port_name", id)
    end
    def get_input_port_type(id : Int64) : Godot::VisualShaderNode::PortType
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_input_port_type
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::VisualShaderNode::PortType)
    end
    def insert_output_port(id : Int64, get_type : Godot::VisualShaderNode::PortType | Int, name : String) : String
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(name)
      arg_2 = str_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_call_str("insert_output_port", id, get_type, name)
    ensure
      Bridge.free_string(str_2)
    end
    def remove_output_port(id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_remove_output_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def move_output_port(from : Int64, to : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_move_output_port
      val_0 = from.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = to.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_output_port_name(id : Int64, name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_output_port_name
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(name)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_1)
      end
    end
    def set_output_port_type(id : Int64, get_type : Godot::VisualShaderNode::PortType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_output_port_type
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_output_port_count(count : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_output_port_count
      val_0 = count.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_output_port_count() : Int64
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_output_port_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_output_port_name(id : Int64) : String
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_call_str("get_output_port_name", id)
    end
    def get_output_port_type(id : Int64) : Godot::VisualShaderNode::PortType
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_output_port_type
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::VisualShaderNode::PortType)
    end
    def add_node(node : VisualShaderNode?, position : Vector2, id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_add_node
      arg_ptr_0 = node ? node.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      val_1 = position
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = id.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_node(id : Int64) : VisualShaderNode
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_node
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), VisualShaderNode)
    end
    # Nil-safe live accessor for `get_node` (returns `nil` when null or freed)
    def get_node?(id : Int64) : VisualShaderNode?
      get_node(id).if_alive
    end
    def set_node_position(id : Int64, position : Vector2) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_set_node_position
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = position
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_node_position(id : Int64) : Vector2
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_node_position
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_val(mb, @pointer, args.to_unsafe.as(Void**), Vector2)
    end
    def get_node_list() : Godot::PackedInt32Array
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_node_list
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(30, ret_buf.to_unsafe.as(Void*), Godot::PackedInt32Array, destroy: true)
    end
    def get_valid_node_id() : Int64
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_valid_node_id
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def remove_node(id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_remove_node
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def replace_node(id : Int64, new_class : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_replace_node
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      sn_1 = Bridge.make_string_name(new_class)
      arg_1 = sn_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_1)
      end
    end
    def is_node_connection(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_is_node_connection
      val_0 = from_node.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_port.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = to_node.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_port.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `is_node_connection`
    def is_node_connection?(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      is_node_connection(from_node, from_port, to_node, to_port)
    end
    # Predicate alias for `is_node_connection`
    def node_connection?(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      is_node_connection(from_node, from_port, to_node, to_port)
    end
    def can_connect_nodes(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_can_connect_nodes
      val_0 = from_node.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_port.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = to_node.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_port.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `can_connect_nodes`
    def can_connect_nodes?(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Bool
      can_connect_nodes(from_node, from_port, to_node, to_port)
    end
    def connect_nodes(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Godot::Error
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_connect_nodes
      val_0 = from_node.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_port.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = to_node.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_port.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
    end
    def disconnect_nodes(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_disconnect_nodes
      val_0 = from_node.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_port.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = to_node.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_port.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def connect_nodes_forced(from_node : Int64, from_port : Int64, to_node : Int64, to_port : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_connect_nodes_forced
      val_0 = from_node.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = from_port.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = to_node.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = to_port.to_i64
      arg_3 = pointerof(val_3).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_node_connections() : Godot::GodotArray(Godot::Dictionary)
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_get_node_connections
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Dictionary, destroy: true)
    end
    def attach_node_to_frame(id : Int64, frame : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_attach_node_to_frame
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = frame.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def detach_node_from_frame(id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderGroup.mb_detach_node_from_frame
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Property `group_name` getter
    def group_name
      get_group_name
    end
    # Property `group_name` setter
    def group_name=(val)
      set_group_name(val)
    end
    # Property `input_port_count` getter
    def input_port_count
      get_input_port_count
    end
    # Property `input_port_count` setter
    def input_port_count=(val : Int | Enum)
      set_input_port_count(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `output_port_count` getter
    def output_port_count
      get_output_port_count
    end
    # Property `output_port_count` setter
    def output_port_count=(val : Int | Enum)
      set_output_port_count(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNode
      @@mb_get_default_input_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_input_port : Void*
        addr = @@mb_get_default_input_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "get_default_input_port", 1894493699_i64)
        @@mb_get_default_input_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_output_port_for_preview : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_output_port_for_preview : Void*
        addr = @@mb_set_output_port_for_preview
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "set_output_port_for_preview", 1286410249_i64)
        @@mb_set_output_port_for_preview = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_output_port_for_preview : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_output_port_for_preview : Void*
        addr = @@mb_get_output_port_for_preview
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "get_output_port_for_preview", 3905245786_i64)
        @@mb_get_output_port_for_preview = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_input_port_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_input_port_default_value : Void*
        addr = @@mb_set_input_port_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "set_input_port_default_value", 150923387_i64)
        @@mb_set_input_port_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_port_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_port_default_value : Void*
        addr = @@mb_get_input_port_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "get_input_port_default_value", 4227898402_i64)
        @@mb_get_input_port_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_input_port_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_input_port_default_value : Void*
        addr = @@mb_remove_input_port_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "remove_input_port_default_value", 1286410249_i64)
        @@mb_remove_input_port_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_clear_default_input_values : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_clear_default_input_values : Void*
        addr = @@mb_clear_default_input_values
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "clear_default_input_values", 3218959716_i64)
        @@mb_clear_default_input_values = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_input_values : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_input_values : Void*
        addr = @@mb_set_default_input_values
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "set_default_input_values", 381264803_i64)
        @@mb_set_default_input_values = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_input_values : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_input_values : Void*
        addr = @@mb_get_default_input_values
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "get_default_input_values", 3995934104_i64)
        @@mb_get_default_input_values = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_frame : Void*
        addr = @@mb_set_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "set_frame", 1286410249_i64)
        @@mb_set_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_frame : Void*
        addr = @@mb_get_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNode", "get_frame", 3905245786_i64)
        @@mb_get_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNode < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum PortType : Int64
      PortTypeScalar = 0_i64
      PortTypeScalarInt = 1_i64
      PortTypeScalarUint = 2_i64
      PortTypeVector2d = 3_i64
      PortTypeVector3d = 4_i64
      PortTypeVector4d = 5_i64
      PortTypeBoolean = 6_i64
      PortTypeTransform = 7_i64
      PortTypeSampler = 8_i64
      PortTypeMax = 9_i64
    end
    def get_default_input_port(get_type : PortType | Int) : Int64
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_get_default_input_port
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_output_port_for_preview(port : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_set_output_port_for_preview
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_output_port_for_preview() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_get_output_port_for_preview
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_input_port_default_value(port : Int64, value : Pointer(Void), prev_value : Pointer(Void)? = nil) : Void
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_set_input_port_default_value
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = value
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = prev_value
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_input_port_default_value(port : Int64) : Pointer(Void)
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_get_input_port_default_value
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      ret_var = StaticArray(UInt8, 24).new(0_u8)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_var.to_unsafe.as(Void*))
      Bridge.unpack_variant_return_ptr(ret_var.to_unsafe.as(Void*))
    end
    def remove_input_port_default_value(port : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_remove_input_port_default_value
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def clear_default_input_values() : Void
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_clear_default_input_values
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_default_input_values(values : Godot::GodotArray | ::Array) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_set_default_input_values
      arr_0 = Bridge.make_godot_array(values)
      arg_0 = arr_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(28, arr_0)
      end
    end
    def get_default_input_values() : Godot::GodotArray(Godot::Variant)
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_get_default_input_values
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Variant, destroy: true)
    end
    def set_frame(frame : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_set_frame
      val_0 = frame.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_frame() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNode.mb_get_frame
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `output_port_for_preview` getter
    def output_port_for_preview
      get_output_port_for_preview
    end
    # Property `output_port_for_preview` setter
    def output_port_for_preview=(val : Int | Enum)
      set_output_port_for_preview(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `default_input_values` getter
    def default_input_values
      get_default_input_values
    end
    # Property `default_input_values` setter
    def default_input_values=(val)
      set_default_input_values(val)
    end
    # Property `linked_parent_graph_frame` getter
    def linked_parent_graph_frame
      get_frame
    end
    # Property `linked_parent_graph_frame` setter
    def linked_parent_graph_frame=(val : Int | Enum)
      set_frame(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeBillboard
      @@mb_set_billboard_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_billboard_type : Void*
        addr = @@mb_set_billboard_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBillboard", "set_billboard_type", 1227463289_i64)
        @@mb_set_billboard_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_billboard_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_billboard_type : Void*
        addr = @@mb_get_billboard_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBillboard", "get_billboard_type", 3724188517_i64)
        @@mb_get_billboard_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_keep_scale_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_keep_scale_enabled : Void*
        addr = @@mb_set_keep_scale_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBillboard", "set_keep_scale_enabled", 2586408642_i64)
        @@mb_set_keep_scale_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_keep_scale_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_keep_scale_enabled : Void*
        addr = @@mb_is_keep_scale_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBillboard", "is_keep_scale_enabled", 36873697_i64)
        @@mb_is_keep_scale_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeBillboard < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum BillboardType : Int64
      BillboardTypeDisabled = 0_i64
      BillboardTypeEnabled = 1_i64
      BillboardTypeFixedY = 2_i64
      BillboardTypeParticles = 3_i64
      BillboardTypeMax = 4_i64
    end
    def set_billboard_type(billboard_type : BillboardType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeBillboard.mb_set_billboard_type
      val_0 = billboard_type.is_a?(Int) ? billboard_type.to_i64 : billboard_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_billboard_type() : BillboardType
      mb = ::Godot::MethodBinds::VisualShaderNodeBillboard.mb_get_billboard_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, BillboardType)
    end
    def set_keep_scale_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeBillboard.mb_set_keep_scale_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_keep_scale_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeBillboard.mb_is_keep_scale_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_keep_scale_enabled`
    def is_keep_scale_enabled?() : Bool
      is_keep_scale_enabled()
    end
    # Predicate alias for `is_keep_scale_enabled`
    def keep_scale_enabled?() : Bool
      is_keep_scale_enabled()
    end
    # Property `billboard_type` getter
    def billboard_type
      get_billboard_type
    end
    # Property `billboard_type` setter
    def billboard_type=(val : Int | Enum)
      set_billboard_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `keep_scale` getter
    def keep_scale
      is_keep_scale_enabled
    end
    def keep_scale?
      keep_scale
    end
    # Property `keep_scale` setter
    def keep_scale=(val)
      set_keep_scale_enabled(val)
    end
  end
  class VisualShaderNodeConstant < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeBooleanConstant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBooleanConstant", "set_constant", 2586408642_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBooleanConstant", "get_constant", 36873697_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeBooleanConstant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeBooleanConstant.mb_set_constant
      val_0 = constant
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeBooleanConstant.mb_get_constant
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_constant`
    def get_constant?() : Bool
      get_constant()
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    def constant?
      constant
    end
    # Property `constant` setter
    def constant=(val)
      set_constant(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeParameter
      @@mb_set_parameter_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_parameter_name : Void*
        addr = @@mb_set_parameter_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameter", "set_parameter_name", 83702148_i64)
        @@mb_set_parameter_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_parameter_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_parameter_name : Void*
        addr = @@mb_get_parameter_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameter", "get_parameter_name", 201670096_i64)
        @@mb_get_parameter_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_qualifier : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_qualifier : Void*
        addr = @@mb_set_qualifier
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameter", "set_qualifier", 1276489447_i64)
        @@mb_set_qualifier = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_qualifier : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_qualifier : Void*
        addr = @@mb_get_qualifier
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameter", "get_qualifier", 3558406205_i64)
        @@mb_get_qualifier = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_instance_index : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_instance_index : Void*
        addr = @@mb_set_instance_index
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameter", "set_instance_index", 1286410249_i64)
        @@mb_set_instance_index = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_instance_index : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_instance_index : Void*
        addr = @@mb_get_instance_index
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameter", "get_instance_index", 3905245786_i64)
        @@mb_get_instance_index = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParameter < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Qualifier : Int64
      QualNone = 0_i64
      QualGlobal = 1_i64
      QualInstance = 2_i64
      QualInstanceIndex = 3_i64
      QualMax = 4_i64
    end
    def set_parameter_name(name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeParameter.mb_set_parameter_name
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_parameter_name() : String
      godot_call_str("get_parameter_name")
    end
    def set_qualifier(qualifier : Qualifier | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParameter.mb_set_qualifier
      val_0 = qualifier.is_a?(Int) ? qualifier.to_i64 : qualifier.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_qualifier() : Qualifier
      mb = ::Godot::MethodBinds::VisualShaderNodeParameter.mb_get_qualifier
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Qualifier)
    end
    def set_instance_index(instance_index : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParameter.mb_set_instance_index
      val_0 = instance_index.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_instance_index() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeParameter.mb_get_instance_index
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `parameter_name` getter
    def parameter_name
      get_parameter_name
    end
    # Property `parameter_name` setter
    def parameter_name=(val)
      set_parameter_name(val)
    end
    # Property `qualifier` getter
    def qualifier
      get_qualifier
    end
    # Property `qualifier` setter
    def qualifier=(val : Int | Enum)
      set_qualifier(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `instance_index` getter
    def instance_index
      get_instance_index
    end
    # Property `instance_index` setter
    def instance_index=(val : Int | Enum)
      set_instance_index(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeBooleanParameter
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBooleanParameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBooleanParameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBooleanParameter", "set_default_value", 2586408642_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeBooleanParameter", "get_default_value", 36873697_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeBooleanParameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeBooleanParameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeBooleanParameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeBooleanParameter.mb_set_default_value
      val_0 = value
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeBooleanParameter.mb_get_default_value
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_default_value`
    def get_default_value?() : Bool
      get_default_value()
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    def default_value?
      default_value
    end
    # Property `default_value` setter
    def default_value=(val)
      set_default_value(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeClamp
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeClamp", "set_op_type", 405010749_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeClamp", "get_op_type", 233276050_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeClamp < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeFloat = 0_i64
      OpTypeInt = 1_i64
      OpTypeUint = 2_i64
      OpTypeVector2d = 3_i64
      OpTypeVector3d = 4_i64
      OpTypeVector4d = 5_i64
      OpTypeMax = 6_i64
    end
    def set_op_type(op_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeClamp.mb_set_op_type
      val_0 = op_type.is_a?(Int) ? op_type.to_i64 : op_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeClamp.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeColorConstant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorConstant", "set_constant", 2920490490_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorConstant", "get_constant", 3444240500_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeColorConstant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Color) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeColorConstant.mb_set_constant
      val_0 = constant
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Color
      mb = ::Godot::MethodBinds::VisualShaderNodeColorConstant.mb_get_constant
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Color)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val)
      set_constant(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeColorFunc
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorFunc", "set_function", 3973396138_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorFunc", "get_function", 554863321_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeColorFunc < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncGrayscale = 0_i64
      FuncHsv2rgb = 1_i64
      FuncRgb2hsv = 2_i64
      FuncSepia = 3_i64
      FuncLinearToSrgb = 4_i64
      FuncSrgbToLinear = 5_i64
      FuncMax = 6_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeColorFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeColorFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeColorOp
      @@mb_set_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_operator : Void*
        addr = @@mb_set_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorOp", "set_operator", 4260370673_i64)
        @@mb_set_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_operator : Void*
        addr = @@mb_get_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorOp", "get_operator", 1950956529_i64)
        @@mb_get_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeColorOp < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Operator : Int64
      OpScreen = 0_i64
      OpDifference = 1_i64
      OpDarken = 2_i64
      OpLighten = 3_i64
      OpOverlay = 4_i64
      OpDodge = 5_i64
      OpBurn = 6_i64
      OpSoftLight = 7_i64
      OpHardLight = 8_i64
      OpMax = 9_i64
    end
    def set_operator(op : Operator | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeColorOp.mb_set_operator
      val_0 = op.is_a?(Int) ? op.to_i64 : op.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_operator() : Operator
      mb = ::Godot::MethodBinds::VisualShaderNodeColorOp.mb_get_operator
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Operator)
    end
    # Property `operator` getter
    def operator
      get_operator
    end
    # Property `operator` setter
    def operator=(val : Int | Enum)
      set_operator(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeColorParameter
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorParameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorParameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorParameter", "set_default_value", 2920490490_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeColorParameter", "get_default_value", 3444240500_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeColorParameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeColorParameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeColorParameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Color) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeColorParameter.mb_set_default_value
      val_0 = value
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Color
      mb = ::Godot::MethodBinds::VisualShaderNodeColorParameter.mb_get_default_value
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Color)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val)
      set_default_value(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeResizableBase
      @@mb_set_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_size : Void*
        addr = @@mb_set_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeResizableBase", "set_size", 743155724_i64)
        @@mb_set_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_size : Void*
        addr = @@mb_get_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeResizableBase", "get_size", 3341600327_i64)
        @@mb_get_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeResizableBase < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_size(size : Vector2) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeResizableBase.mb_set_size
      val_0 = size
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_size() : Vector2
      mb = ::Godot::MethodBinds::VisualShaderNodeResizableBase.mb_get_size
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector2)
    end
    # Property `size` getter
    def size
      get_size
    end
    # Property `size` setter
    def size=(val)
      set_size(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeFrame
      @@mb_set_title : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_title : Void*
        addr = @@mb_set_title
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "set_title", 83702148_i64)
        @@mb_set_title = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_title : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_title : Void*
        addr = @@mb_get_title
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "get_title", 201670096_i64)
        @@mb_get_title = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_tint_color_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_tint_color_enabled : Void*
        addr = @@mb_set_tint_color_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "set_tint_color_enabled", 2586408642_i64)
        @@mb_set_tint_color_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_tint_color_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_tint_color_enabled : Void*
        addr = @@mb_is_tint_color_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "is_tint_color_enabled", 36873697_i64)
        @@mb_is_tint_color_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_tint_color : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_tint_color : Void*
        addr = @@mb_set_tint_color
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "set_tint_color", 2920490490_i64)
        @@mb_set_tint_color = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_tint_color : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_tint_color : Void*
        addr = @@mb_get_tint_color
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "get_tint_color", 3444240500_i64)
        @@mb_get_tint_color = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_autoshrink_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_autoshrink_enabled : Void*
        addr = @@mb_set_autoshrink_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "set_autoshrink_enabled", 2586408642_i64)
        @@mb_set_autoshrink_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_autoshrink_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_autoshrink_enabled : Void*
        addr = @@mb_is_autoshrink_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "is_autoshrink_enabled", 36873697_i64)
        @@mb_is_autoshrink_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_attached_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_attached_node : Void*
        addr = @@mb_add_attached_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "add_attached_node", 1286410249_i64)
        @@mb_add_attached_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_attached_node : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_attached_node : Void*
        addr = @@mb_remove_attached_node
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "remove_attached_node", 1286410249_i64)
        @@mb_remove_attached_node = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_attached_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_attached_nodes : Void*
        addr = @@mb_set_attached_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "set_attached_nodes", 3614634198_i64)
        @@mb_set_attached_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_attached_nodes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_attached_nodes : Void*
        addr = @@mb_get_attached_nodes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFrame", "get_attached_nodes", 1930428628_i64)
        @@mb_get_attached_nodes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeFrame < Godot::VisualShaderNodeResizableBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_title(title : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_set_title
      str_0 = Bridge.make_string(title)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_title() : String
      godot_call_str("get_title")
    end
    def set_tint_color_enabled(enable : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_set_tint_color_enabled
      val_0 = enable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_tint_color_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_is_tint_color_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_tint_color_enabled`
    def is_tint_color_enabled?() : Bool
      is_tint_color_enabled()
    end
    # Predicate alias for `is_tint_color_enabled`
    def tint_color_enabled?() : Bool
      is_tint_color_enabled()
    end
    def set_tint_color(color : Color) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_set_tint_color
      val_0 = color
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_tint_color() : Color
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_get_tint_color
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Color)
    end
    def set_autoshrink_enabled(enable : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_set_autoshrink_enabled
      val_0 = enable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_autoshrink_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_is_autoshrink_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_autoshrink_enabled`
    def is_autoshrink_enabled?() : Bool
      is_autoshrink_enabled()
    end
    # Predicate alias for `is_autoshrink_enabled`
    def autoshrink_enabled?() : Bool
      is_autoshrink_enabled()
    end
    def add_attached_node(node : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_add_attached_node
      val_0 = node.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def remove_attached_node(node : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_remove_attached_node
      val_0 = node.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_attached_nodes(attached_nodes : Godot::PackedInt32Array | ::Array(Int32)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_set_attached_nodes
      pba_0 = Bridge.make_packed_array(30, attached_nodes)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(30, pba_0)
      end
    end
    def get_attached_nodes() : Godot::PackedInt32Array
      mb = ::Godot::MethodBinds::VisualShaderNodeFrame.mb_get_attached_nodes
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(30, ret_buf.to_unsafe.as(Void*), Godot::PackedInt32Array, destroy: true)
    end
    # Property `title` getter
    def title
      get_title
    end
    # Property `title` setter
    def title=(val)
      set_title(val)
    end
    # Property `tint_color_enabled` getter
    def tint_color_enabled
      is_tint_color_enabled
    end
    # Property `tint_color_enabled` setter
    def tint_color_enabled=(val)
      set_tint_color_enabled(val)
    end
    # Property `tint_color` getter
    def tint_color
      get_tint_color
    end
    # Property `tint_color` setter
    def tint_color=(val)
      set_tint_color(val)
    end
    # Property `autoshrink` getter
    def autoshrink
      is_autoshrink_enabled
    end
    def autoshrink?
      autoshrink
    end
    # Property `autoshrink` setter
    def autoshrink=(val)
      set_autoshrink_enabled(val)
    end
    # Property `attached_nodes` getter
    def attached_nodes
      get_attached_nodes
    end
    # Property `attached_nodes` setter
    def attached_nodes=(val)
      set_attached_nodes(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeComment
      @@mb_set_description : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_description : Void*
        addr = @@mb_set_description
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeComment", "set_description", 83702148_i64)
        @@mb_set_description = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_description : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_description : Void*
        addr = @@mb_get_description
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeComment", "get_description", 201670096_i64)
        @@mb_get_description = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeComment < Godot::VisualShaderNodeFrame
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_description(description : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeComment.mb_set_description
      str_0 = Bridge.make_string(description)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_description() : String
      godot_call_str("get_description")
    end
    # Property `description` getter
    def description
      get_description
    end
    # Property `description` setter
    def description=(val)
      set_description(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeCompare
      @@mb_set_comparison_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_comparison_type : Void*
        addr = @@mb_set_comparison_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCompare", "set_comparison_type", 516558320_i64)
        @@mb_set_comparison_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_comparison_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_comparison_type : Void*
        addr = @@mb_get_comparison_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCompare", "get_comparison_type", 3495315961_i64)
        @@mb_get_comparison_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCompare", "set_function", 2370951349_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCompare", "get_function", 4089164265_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_condition : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_condition : Void*
        addr = @@mb_set_condition
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCompare", "set_condition", 918742392_i64)
        @@mb_set_condition = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_condition : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_condition : Void*
        addr = @@mb_get_condition
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCompare", "get_condition", 3281078941_i64)
        @@mb_get_condition = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeCompare < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum ComparisonType : Int64
      CtypeScalar = 0_i64
      CtypeScalarInt = 1_i64
      CtypeScalarUint = 2_i64
      CtypeVector2d = 3_i64
      CtypeVector3d = 4_i64
      CtypeVector4d = 5_i64
      CtypeBoolean = 6_i64
      CtypeTransform = 7_i64
      CtypeMax = 8_i64
    end
    enum Function : Int64
      FuncEqual = 0_i64
      FuncNotEqual = 1_i64
      FuncGreaterThan = 2_i64
      FuncGreaterThanEqual = 3_i64
      FuncLessThan = 4_i64
      FuncLessThanEqual = 5_i64
      FuncMax = 6_i64
    end
    enum Condition : Int64
      CondAll = 0_i64
      CondAny = 1_i64
      CondMax = 2_i64
    end
    def set_comparison_type(get_type : ComparisonType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCompare.mb_set_comparison_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_comparison_type() : ComparisonType
      mb = ::Godot::MethodBinds::VisualShaderNodeCompare.mb_get_comparison_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, ComparisonType)
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCompare.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeCompare.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    def set_condition(condition : Condition | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCompare.mb_set_condition
      val_0 = condition.is_a?(Int) ? condition.to_i64 : condition.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_condition() : Condition
      mb = ::Godot::MethodBinds::VisualShaderNodeCompare.mb_get_condition
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Condition)
    end
    # Property `type` getter
    def get_type
      get_comparison_type
    end
    # Property `type` setter
    def get_type=(val : Int | Enum)
      set_comparison_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `condition` getter
    def condition
      get_condition
    end
    # Property `condition` setter
    def condition=(val : Int | Enum)
      set_condition(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeCubemap
      @@mb_set_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_source : Void*
        addr = @@mb_set_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCubemap", "set_source", 1625400621_i64)
        @@mb_set_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_source : Void*
        addr = @@mb_get_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCubemap", "get_source", 2222048781_i64)
        @@mb_get_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_cube_map : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_cube_map : Void*
        addr = @@mb_set_cube_map
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCubemap", "set_cube_map", 1278366092_i64)
        @@mb_set_cube_map = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_cube_map : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_cube_map : Void*
        addr = @@mb_get_cube_map
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCubemap", "get_cube_map", 3984243839_i64)
        @@mb_get_cube_map = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_texture_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture_type : Void*
        addr = @@mb_set_texture_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCubemap", "set_texture_type", 1899718876_i64)
        @@mb_set_texture_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture_type : Void*
        addr = @@mb_get_texture_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCubemap", "get_texture_type", 3356498888_i64)
        @@mb_get_texture_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeCubemap < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Source : Int64
      SourceTexture = 0_i64
      SourcePort = 1_i64
      SourceMax = 2_i64
    end
    enum TextureType : Int64
      TypeData = 0_i64
      TypeColor = 1_i64
      TypeNormalMap = 2_i64
      TypeMax = 3_i64
    end
    def set_source(value : Source | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCubemap.mb_set_source
      val_0 = value.is_a?(Int) ? value.to_i64 : value.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_source() : Source
      mb = ::Godot::MethodBinds::VisualShaderNodeCubemap.mb_get_source
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Source)
    end
    def set_cube_map(value : TextureLayered?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCubemap.mb_set_cube_map
      arg_ptr_0 = value ? value.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_cube_map() : TextureLayered
      mb = ::Godot::MethodBinds::VisualShaderNodeCubemap.mb_get_cube_map
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, TextureLayered)
    end
    # Nil-safe live accessor for `get_cube_map` (returns `nil` when null or freed)
    def get_cube_map?() : TextureLayered?
      get_cube_map().if_alive
    end
    # Nil-safe shorthand accessor for `get_cube_map?`
    def cube_map? : TextureLayered?
      get_cube_map?
    end
    def set_texture_type(value : TextureType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCubemap.mb_set_texture_type
      val_0 = value.is_a?(Int) ? value.to_i64 : value.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture_type() : TextureType
      mb = ::Godot::MethodBinds::VisualShaderNodeCubemap.mb_get_texture_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, TextureType)
    end
    # Property `source` getter
    def source
      get_source
    end
    # Property `source` setter
    def source=(val : Int | Enum)
      set_source(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `cube_map` getter
    def cube_map
      get_cube_map
    end
    # Property `cube_map` setter
    def cube_map=(val)
      set_cube_map(val)
    end
    # Property `texture_type` getter
    def texture_type
      get_texture_type
    end
    # Property `texture_type` setter
    def texture_type=(val : Int | Enum)
      set_texture_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeTextureParameter
      @@mb_set_texture_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture_type : Void*
        addr = @@mb_set_texture_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "set_texture_type", 2227296876_i64)
        @@mb_set_texture_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture_type : Void*
        addr = @@mb_get_texture_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "get_texture_type", 367922070_i64)
        @@mb_get_texture_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_color_default : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_color_default : Void*
        addr = @@mb_set_color_default
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "set_color_default", 4217624432_i64)
        @@mb_set_color_default = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_color_default : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_color_default : Void*
        addr = @@mb_get_color_default
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "get_color_default", 3837060134_i64)
        @@mb_get_color_default = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_texture_filter : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture_filter : Void*
        addr = @@mb_set_texture_filter
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "set_texture_filter", 2147684752_i64)
        @@mb_set_texture_filter = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture_filter : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture_filter : Void*
        addr = @@mb_get_texture_filter
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "get_texture_filter", 4184490817_i64)
        @@mb_get_texture_filter = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_texture_repeat : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture_repeat : Void*
        addr = @@mb_set_texture_repeat
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "set_texture_repeat", 2036143070_i64)
        @@mb_set_texture_repeat = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture_repeat : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture_repeat : Void*
        addr = @@mb_get_texture_repeat
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "get_texture_repeat", 1690132794_i64)
        @@mb_get_texture_repeat = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_texture_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture_source : Void*
        addr = @@mb_set_texture_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "set_texture_source", 1212687372_i64)
        @@mb_set_texture_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture_source : Void*
        addr = @@mb_get_texture_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTextureParameter", "get_texture_source", 2039092262_i64)
        @@mb_get_texture_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTextureParameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum TextureType : Int64
      TypeData = 0_i64
      TypeColor = 1_i64
      TypeNormalMap = 2_i64
      TypeAnisotropy = 3_i64
      TypeMax = 4_i64
    end
    enum ColorDefault : Int64
      ColorDefaultWhite = 0_i64
      ColorDefaultBlack = 1_i64
      ColorDefaultTransparent = 2_i64
      ColorDefaultMax = 3_i64
    end
    enum TextureFilter : Int64
      FilterDefault = 0_i64
      FilterNearest = 1_i64
      FilterLinear = 2_i64
      FilterNearestMipmap = 3_i64
      FilterLinearMipmap = 4_i64
      FilterNearestMipmapAnisotropic = 5_i64
      FilterLinearMipmapAnisotropic = 6_i64
      FilterMax = 7_i64
    end
    enum TextureRepeat : Int64
      RepeatDefault = 0_i64
      RepeatEnabled = 1_i64
      RepeatDisabled = 2_i64
      RepeatMax = 3_i64
    end
    enum TextureSource : Int64
      SourceNone = 0_i64
      SourceScreen = 1_i64
      SourceDepth = 2_i64
      SourceNormalRoughness = 3_i64
      SourceMax = 4_i64
    end
    def set_texture_type(get_type : TextureType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_set_texture_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture_type() : TextureType
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_get_texture_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, TextureType)
    end
    def set_color_default(color : ColorDefault | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_set_color_default
      val_0 = color.is_a?(Int) ? color.to_i64 : color.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_color_default() : ColorDefault
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_get_color_default
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, ColorDefault)
    end
    def set_texture_filter(filter : TextureFilter | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_set_texture_filter
      val_0 = filter.is_a?(Int) ? filter.to_i64 : filter.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture_filter() : TextureFilter
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_get_texture_filter
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, TextureFilter)
    end
    def set_texture_repeat(repeat : TextureRepeat | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_set_texture_repeat
      val_0 = repeat.is_a?(Int) ? repeat.to_i64 : repeat.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture_repeat() : TextureRepeat
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_get_texture_repeat
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, TextureRepeat)
    end
    def set_texture_source(source : TextureSource | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_set_texture_source
      val_0 = source.is_a?(Int) ? source.to_i64 : source.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture_source() : TextureSource
      mb = ::Godot::MethodBinds::VisualShaderNodeTextureParameter.mb_get_texture_source
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, TextureSource)
    end
    # Property `texture_type` getter
    def texture_type
      get_texture_type
    end
    # Property `texture_type` setter
    def texture_type=(val : Int | Enum)
      set_texture_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `color_default` getter
    def color_default
      get_color_default
    end
    # Property `color_default` setter
    def color_default=(val : Int | Enum)
      set_color_default(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `texture_filter` getter
    def texture_filter
      get_texture_filter
    end
    # Property `texture_filter` setter
    def texture_filter=(val : Int | Enum)
      set_texture_filter(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `texture_repeat` getter
    def texture_repeat
      get_texture_repeat
    end
    # Property `texture_repeat` setter
    def texture_repeat=(val : Int | Enum)
      set_texture_repeat(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `texture_source` getter
    def texture_source
      get_texture_source
    end
    # Property `texture_source` setter
    def texture_source=(val : Int | Enum)
      set_texture_source(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeCubemapParameter < Godot::VisualShaderNodeTextureParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeCurveTexture
      @@mb_set_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture : Void*
        addr = @@mb_set_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCurveTexture", "set_texture", 181872837_i64)
        @@mb_set_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture : Void*
        addr = @@mb_get_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCurveTexture", "get_texture", 2800800579_i64)
        @@mb_get_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeCurveTexture < Godot::VisualShaderNodeResizableBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_texture(texture : CurveTexture?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCurveTexture.mb_set_texture
      arg_ptr_0 = texture ? texture.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture() : CurveTexture
      mb = ::Godot::MethodBinds::VisualShaderNodeCurveTexture.mb_get_texture
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, CurveTexture)
    end
    # Nil-safe live accessor for `get_texture` (returns `nil` when null or freed)
    def get_texture?() : CurveTexture?
      get_texture().if_alive
    end
    # Nil-safe shorthand accessor for `get_texture?`
    def texture? : CurveTexture?
      get_texture?
    end
    # Property `texture` getter
    def texture
      get_texture
    end
    # Property `texture` setter
    def texture=(val)
      set_texture(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeCurveXYZTexture
      @@mb_set_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture : Void*
        addr = @@mb_set_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCurveXYZTexture", "set_texture", 8031783_i64)
        @@mb_set_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture : Void*
        addr = @@mb_get_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCurveXYZTexture", "get_texture", 1950275015_i64)
        @@mb_get_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeCurveXYZTexture < Godot::VisualShaderNodeResizableBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_texture(texture : CurveXYZTexture?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeCurveXYZTexture.mb_set_texture
      arg_ptr_0 = texture ? texture.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture() : CurveXYZTexture
      mb = ::Godot::MethodBinds::VisualShaderNodeCurveXYZTexture.mb_get_texture
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, CurveXYZTexture)
    end
    # Nil-safe live accessor for `get_texture` (returns `nil` when null or freed)
    def get_texture?() : CurveXYZTexture?
      get_texture().if_alive
    end
    # Nil-safe shorthand accessor for `get_texture?`
    def texture? : CurveXYZTexture?
      get_texture?
    end
    # Property `texture` getter
    def texture
      get_texture
    end
    # Property `texture` setter
    def texture=(val)
      set_texture(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeCustom
      @@mb_get_option_index : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_option_index : Void*
        addr = @@mb_get_option_index
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeCustom", "get_option_index", 923996154_i64)
        @@mb_get_option_index = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeCustom < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_option_index(option : Int64) : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeCustom.mb_get_option_index
      val_0 = option.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Property `initialized` getter
    def initialized
      _is_initialized
    end
    def initialized?
      initialized
    end
    # Property `properties` getter
    def properties
      get_properties
    end
  end
  module MethodBinds
    module VisualShaderNodeDerivativeFunc
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeDerivativeFunc", "set_op_type", 377800221_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeDerivativeFunc", "get_op_type", 3997800514_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeDerivativeFunc", "set_function", 1944704156_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeDerivativeFunc", "get_function", 2389093396_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_precision : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_precision : Void*
        addr = @@mb_set_precision
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeDerivativeFunc", "set_precision", 797270566_i64)
        @@mb_set_precision = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_precision : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_precision : Void*
        addr = @@mb_get_precision
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeDerivativeFunc", "get_precision", 3822547323_i64)
        @@mb_get_precision = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeDerivativeFunc < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeScalar = 0_i64
      OpTypeVector2d = 1_i64
      OpTypeVector3d = 2_i64
      OpTypeVector4d = 3_i64
      OpTypeMax = 4_i64
    end
    enum Function : Int64
      FuncSum = 0_i64
      FuncX = 1_i64
      FuncY = 2_i64
      FuncMax = 3_i64
    end
    enum Precision : Int64
      PrecisionNone = 0_i64
      PrecisionCoarse = 1_i64
      PrecisionFine = 2_i64
      PrecisionMax = 3_i64
    end
    def set_op_type(get_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeDerivativeFunc.mb_set_op_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeDerivativeFunc.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeDerivativeFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeDerivativeFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    def set_precision(precision : Precision | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeDerivativeFunc.mb_set_precision
      val_0 = precision.is_a?(Int) ? precision.to_i64 : precision.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_precision() : Precision
      mb = ::Godot::MethodBinds::VisualShaderNodeDerivativeFunc.mb_get_precision
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Precision)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `precision` getter
    def precision
      get_precision
    end
    # Property `precision` setter
    def precision=(val : Int | Enum)
      set_precision(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeDeterminant < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeDistanceFade < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeDotProduct < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeGroupBase
      @@mb_set_inputs : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_inputs : Void*
        addr = @@mb_set_inputs
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "set_inputs", 83702148_i64)
        @@mb_set_inputs = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_inputs : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_inputs : Void*
        addr = @@mb_get_inputs
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "get_inputs", 201670096_i64)
        @@mb_get_inputs = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_outputs : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_outputs : Void*
        addr = @@mb_set_outputs
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "set_outputs", 83702148_i64)
        @@mb_set_outputs = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_outputs : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_outputs : Void*
        addr = @@mb_get_outputs
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "get_outputs", 201670096_i64)
        @@mb_get_outputs = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_valid_port_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_valid_port_name : Void*
        addr = @@mb_is_valid_port_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "is_valid_port_name", 3927539163_i64)
        @@mb_is_valid_port_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_input_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_input_port : Void*
        addr = @@mb_add_input_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "add_input_port", 2285447957_i64)
        @@mb_add_input_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_input_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_input_port : Void*
        addr = @@mb_remove_input_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "remove_input_port", 1286410249_i64)
        @@mb_remove_input_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_port_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_port_count : Void*
        addr = @@mb_get_input_port_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "get_input_port_count", 3905245786_i64)
        @@mb_get_input_port_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_input_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_input_port : Void*
        addr = @@mb_has_input_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "has_input_port", 1116898809_i64)
        @@mb_has_input_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_clear_input_ports : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_clear_input_ports : Void*
        addr = @@mb_clear_input_ports
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "clear_input_ports", 3218959716_i64)
        @@mb_clear_input_ports = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_output_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_output_port : Void*
        addr = @@mb_add_output_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "add_output_port", 2285447957_i64)
        @@mb_add_output_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_output_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_output_port : Void*
        addr = @@mb_remove_output_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "remove_output_port", 1286410249_i64)
        @@mb_remove_output_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_output_port_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_output_port_count : Void*
        addr = @@mb_get_output_port_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "get_output_port_count", 3905245786_i64)
        @@mb_get_output_port_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_output_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_output_port : Void*
        addr = @@mb_has_output_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "has_output_port", 1116898809_i64)
        @@mb_has_output_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_clear_output_ports : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_clear_output_ports : Void*
        addr = @@mb_clear_output_ports
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "clear_output_ports", 3218959716_i64)
        @@mb_clear_output_ports = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_input_port_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_input_port_name : Void*
        addr = @@mb_set_input_port_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "set_input_port_name", 501894301_i64)
        @@mb_set_input_port_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_input_port_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_input_port_type : Void*
        addr = @@mb_set_input_port_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "set_input_port_type", 3937882851_i64)
        @@mb_set_input_port_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_output_port_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_output_port_name : Void*
        addr = @@mb_set_output_port_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "set_output_port_name", 501894301_i64)
        @@mb_set_output_port_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_output_port_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_output_port_type : Void*
        addr = @@mb_set_output_port_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "set_output_port_type", 3937882851_i64)
        @@mb_set_output_port_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_free_input_port_id : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_free_input_port_id : Void*
        addr = @@mb_get_free_input_port_id
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "get_free_input_port_id", 3905245786_i64)
        @@mb_get_free_input_port_id = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_free_output_port_id : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_free_output_port_id : Void*
        addr = @@mb_get_free_output_port_id
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroupBase", "get_free_output_port_id", 3905245786_i64)
        @@mb_get_free_output_port_id = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeGroupBase < Godot::VisualShaderNodeResizableBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_inputs(inputs : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_set_inputs
      str_0 = Bridge.make_string(inputs)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_inputs() : String
      godot_call_str("get_inputs")
    end
    def set_outputs(outputs : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_set_outputs
      str_0 = Bridge.make_string(outputs)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_outputs() : String
      godot_call_str("get_outputs")
    end
    def is_valid_port_name(name : String) : Bool
      if @destroyed
        _on_dead_engine_access!
        return false
      elsif @pointer.null?
        return false
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_is_valid_port_name
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    # Predicate alias for `is_valid_port_name`
    def is_valid_port_name?(name : String) : Bool
      is_valid_port_name(name)
    end
    # Predicate alias for `is_valid_port_name`
    def valid_port_name?(name : String) : Bool
      is_valid_port_name(name)
    end
    def add_input_port(id : Int64, get_type : Int64, name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_add_input_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(name)
      arg_2 = str_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_2)
      end
    end
    def remove_input_port(id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_remove_input_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_input_port_count() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_get_input_port_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def has_input_port(id : Int64) : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_has_input_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `has_input_port`
    def has_input_port?(id : Int64) : Bool
      has_input_port(id)
    end
    def clear_input_ports() : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_clear_input_ports
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def add_output_port(id : Int64, get_type : Int64, name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_add_output_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(name)
      arg_2 = str_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_2)
      end
    end
    def remove_output_port(id : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_remove_output_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_output_port_count() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_get_output_port_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def has_output_port(id : Int64) : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_has_output_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `has_output_port`
    def has_output_port?(id : Int64) : Bool
      has_output_port(id)
    end
    def clear_output_ports() : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_clear_output_ports
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_input_port_name(id : Int64, name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_set_input_port_name
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(name)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_1)
      end
    end
    def set_input_port_type(id : Int64, get_type : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_set_input_port_type
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_output_port_name(id : Int64, name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_set_output_port_name
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(name)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_1)
      end
    end
    def set_output_port_type(id : Int64, get_type : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_set_output_port_type
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = get_type.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_free_input_port_id() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_get_free_input_port_id
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_free_output_port_id() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeGroupBase.mb_get_free_output_port_id
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
  end
  module MethodBinds
    module VisualShaderNodeExpression
      @@mb_set_expression : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_expression : Void*
        addr = @@mb_set_expression
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeExpression", "set_expression", 83702148_i64)
        @@mb_set_expression = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_expression : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_expression : Void*
        addr = @@mb_get_expression
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeExpression", "get_expression", 201670096_i64)
        @@mb_get_expression = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeExpression < Godot::VisualShaderNodeGroupBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_expression(expression : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeExpression.mb_set_expression
      str_0 = Bridge.make_string(expression)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_expression() : String
      godot_call_str("get_expression")
    end
    # Property `expression` getter
    def expression
      get_expression
    end
    # Property `expression` setter
    def expression=(val)
      set_expression(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeVectorBase
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVectorBase", "set_op_type", 1692596998_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVectorBase", "get_op_type", 2568738462_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVectorBase < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeVector2d = 0_i64
      OpTypeVector3d = 1_i64
      OpTypeVector4d = 2_i64
      OpTypeMax = 3_i64
    end
    def set_op_type(get_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVectorBase.mb_set_op_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeVectorBase.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeFaceForward < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeFloatConstant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatConstant", "set_constant", 373806689_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatConstant", "get_constant", 1740695150_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeFloatConstant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Float64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatConstant.mb_set_constant
      val_0 = constant.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Float64
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatConstant.mb_get_constant
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val : Number)
      set_constant(val.to_f64)
    end
  end
  module MethodBinds
    module VisualShaderNodeFloatFunc
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatFunc", "set_function", 536026177_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatFunc", "get_function", 2033948868_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeFloatFunc < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncSin = 0_i64
      FuncCos = 1_i64
      FuncTan = 2_i64
      FuncAsin = 3_i64
      FuncAcos = 4_i64
      FuncAtan = 5_i64
      FuncSinh = 6_i64
      FuncCosh = 7_i64
      FuncTanh = 8_i64
      FuncLog = 9_i64
      FuncExp = 10_i64
      FuncSqrt = 11_i64
      FuncAbs = 12_i64
      FuncSign = 13_i64
      FuncFloor = 14_i64
      FuncRound = 15_i64
      FuncCeil = 16_i64
      FuncFract = 17_i64
      FuncSaturate = 18_i64
      FuncNegate = 19_i64
      FuncAcosh = 20_i64
      FuncAsinh = 21_i64
      FuncAtanh = 22_i64
      FuncDegrees = 23_i64
      FuncExp2 = 24_i64
      FuncInverseSqrt = 25_i64
      FuncLog2 = 26_i64
      FuncRadians = 27_i64
      FuncReciprocal = 28_i64
      FuncRoundeven = 29_i64
      FuncTrunc = 30_i64
      FuncOneminus = 31_i64
      FuncMax = 32_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeFloatOp
      @@mb_set_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_operator : Void*
        addr = @@mb_set_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatOp", "set_operator", 2488468047_i64)
        @@mb_set_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_operator : Void*
        addr = @@mb_get_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatOp", "get_operator", 1867979390_i64)
        @@mb_get_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeFloatOp < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Operator : Int64
      OpAdd = 0_i64
      OpSub = 1_i64
      OpMul = 2_i64
      OpDiv = 3_i64
      OpMod = 4_i64
      OpPow = 5_i64
      OpMax = 6_i64
      OpMin = 7_i64
      OpAtan2 = 8_i64
      OpStep = 9_i64
      OpEnumSize = 10_i64
    end
    def set_operator(op : Operator | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatOp.mb_set_operator
      val_0 = op.is_a?(Int) ? op.to_i64 : op.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_operator() : Operator
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatOp.mb_get_operator
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Operator)
    end
    # Property `operator` getter
    def operator
      get_operator
    end
    # Property `operator` setter
    def operator=(val : Int | Enum)
      set_operator(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeFloatParameter
      @@mb_set_hint : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hint : Void*
        addr = @@mb_set_hint
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "set_hint", 3712586466_i64)
        @@mb_set_hint = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hint : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hint : Void*
        addr = @@mb_get_hint
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "get_hint", 3042240429_i64)
        @@mb_get_hint = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_min : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_min : Void*
        addr = @@mb_set_min
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "set_min", 373806689_i64)
        @@mb_set_min = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_min : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_min : Void*
        addr = @@mb_get_min
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "get_min", 1740695150_i64)
        @@mb_get_min = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_max : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_max : Void*
        addr = @@mb_set_max
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "set_max", 373806689_i64)
        @@mb_set_max = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_max : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_max : Void*
        addr = @@mb_get_max
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "get_max", 1740695150_i64)
        @@mb_get_max = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_step : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_step : Void*
        addr = @@mb_set_step
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "set_step", 373806689_i64)
        @@mb_set_step = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_step : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_step : Void*
        addr = @@mb_get_step
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "get_step", 1740695150_i64)
        @@mb_get_step = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "set_default_value", 373806689_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeFloatParameter", "get_default_value", 1740695150_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeFloatParameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Hint : Int64
      HintNone = 0_i64
      HintRange = 1_i64
      HintRangeStep = 2_i64
      HintMax = 3_i64
    end
    def set_hint(hint : Hint | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_set_hint
      val_0 = hint.is_a?(Int) ? hint.to_i64 : hint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hint() : Hint
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_get_hint
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Hint)
    end
    def set_min(value : Float64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_set_min
      val_0 = value.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_min() : Float64
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_get_min
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_max(value : Float64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_set_max
      val_0 = value.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_max() : Float64
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_get_max
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_step(value : Float64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_set_step
      val_0 = value.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_step() : Float64
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_get_step
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Float64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_set_default_value
      val_0 = value.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Float64
      mb = ::Godot::MethodBinds::VisualShaderNodeFloatParameter.mb_get_default_value
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `hint` getter
    def hint
      get_hint
    end
    # Property `hint` setter
    def hint=(val : Int | Enum)
      set_hint(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `min` getter
    def min
      get_min
    end
    # Property `min` setter
    def min=(val : Number)
      set_min(val.to_f64)
    end
    # Property `max` getter
    def max
      get_max
    end
    # Property `max` setter
    def max=(val : Number)
      set_max(val.to_f64)
    end
    # Property `step` getter
    def step
      get_step
    end
    # Property `step` setter
    def step=(val : Number)
      set_step(val.to_f64)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val : Number)
      set_default_value(val.to_f64)
    end
  end
  class VisualShaderNodeFresnel < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeGlobalExpression < Godot::VisualShaderNodeExpression
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeGroup
      @@mb_set_group : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_group : Void*
        addr = @@mb_set_group
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroup", "set_group", 3093265740_i64)
        @@mb_set_group = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_group : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_group : Void*
        addr = @@mb_get_group
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeGroup", "get_group", 1230504110_i64)
        @@mb_get_group = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeGroup < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_group(group : VisualShaderGroup?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeGroup.mb_set_group
      arg_ptr_0 = group ? group.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_group() : VisualShaderGroup
      mb = ::Godot::MethodBinds::VisualShaderNodeGroup.mb_get_group
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, VisualShaderGroup)
    end
    # Nil-safe live accessor for `get_group` (returns `nil` when null or freed)
    def get_group?() : VisualShaderGroup?
      get_group().if_alive
    end
    # Nil-safe shorthand accessor for `get_group?`
    def group? : VisualShaderGroup?
      get_group?
    end
    # Property `group` getter
    def group
      get_group
    end
    # Property `group` setter
    def group=(val)
      set_group(val)
    end
  end
  class VisualShaderNodeGroupInput < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeGroupOutput < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeIf < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeInput
      @@mb_set_input_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_input_name : Void*
        addr = @@mb_set_input_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeInput", "set_input_name", 83702148_i64)
        @@mb_set_input_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_name : Void*
        addr = @@mb_get_input_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeInput", "get_input_name", 201670096_i64)
        @@mb_get_input_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_real_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_real_name : Void*
        addr = @@mb_get_input_real_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeInput", "get_input_real_name", 201670096_i64)
        @@mb_get_input_real_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeInput < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_input_name(name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeInput.mb_set_input_name
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_input_name() : String
      godot_call_str("get_input_name")
    end
    def get_input_real_name() : String
      godot_call_str("get_input_real_name")
    end
    # Property `input_name` getter
    def input_name
      get_input_name
    end
    # Property `input_name` setter
    def input_name=(val)
      set_input_name(val)
    end
    godot_signal input_type_changed
  end
  module MethodBinds
    module VisualShaderNodeIntConstant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntConstant", "set_constant", 1286410249_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntConstant", "get_constant", 3905245786_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeIntConstant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntConstant.mb_set_constant
      val_0 = constant.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeIntConstant.mb_get_constant
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val : Int | Enum)
      set_constant(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeIntFunc
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntFunc", "set_function", 424195284_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntFunc", "get_function", 2753496911_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeIntFunc < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncAbs = 0_i64
      FuncNegate = 1_i64
      FuncSign = 2_i64
      FuncBitwiseNot = 3_i64
      FuncMax = 4_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeIntFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeIntOp
      @@mb_set_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_operator : Void*
        addr = @@mb_set_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntOp", "set_operator", 1677909323_i64)
        @@mb_set_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_operator : Void*
        addr = @@mb_get_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntOp", "get_operator", 1236987913_i64)
        @@mb_get_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeIntOp < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Operator : Int64
      OpAdd = 0_i64
      OpSub = 1_i64
      OpMul = 2_i64
      OpDiv = 3_i64
      OpMod = 4_i64
      OpMax = 5_i64
      OpMin = 6_i64
      OpBitwiseAnd = 7_i64
      OpBitwiseOr = 8_i64
      OpBitwiseXor = 9_i64
      OpBitwiseLeftShift = 10_i64
      OpBitwiseRightShift = 11_i64
      OpEnumSize = 12_i64
    end
    def set_operator(op : Operator | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntOp.mb_set_operator
      val_0 = op.is_a?(Int) ? op.to_i64 : op.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_operator() : Operator
      mb = ::Godot::MethodBinds::VisualShaderNodeIntOp.mb_get_operator
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Operator)
    end
    # Property `operator` getter
    def operator
      get_operator
    end
    # Property `operator` setter
    def operator=(val : Int | Enum)
      set_operator(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeIntParameter
      @@mb_set_hint : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hint : Void*
        addr = @@mb_set_hint
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "set_hint", 2540512075_i64)
        @@mb_set_hint = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hint : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hint : Void*
        addr = @@mb_get_hint
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "get_hint", 4250814924_i64)
        @@mb_get_hint = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_min : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_min : Void*
        addr = @@mb_set_min
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "set_min", 1286410249_i64)
        @@mb_set_min = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_min : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_min : Void*
        addr = @@mb_get_min
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "get_min", 3905245786_i64)
        @@mb_get_min = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_max : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_max : Void*
        addr = @@mb_set_max
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "set_max", 1286410249_i64)
        @@mb_set_max = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_max : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_max : Void*
        addr = @@mb_get_max
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "get_max", 3905245786_i64)
        @@mb_get_max = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_step : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_step : Void*
        addr = @@mb_set_step
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "set_step", 1286410249_i64)
        @@mb_set_step = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_step : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_step : Void*
        addr = @@mb_get_step
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "get_step", 3905245786_i64)
        @@mb_get_step = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_enum_names : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_enum_names : Void*
        addr = @@mb_set_enum_names
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "set_enum_names", 4015028928_i64)
        @@mb_set_enum_names = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_enum_names : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_enum_names : Void*
        addr = @@mb_get_enum_names
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "get_enum_names", 1139954409_i64)
        @@mb_get_enum_names = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "set_default_value", 1286410249_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIntParameter", "get_default_value", 3905245786_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeIntParameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Hint : Int64
      HintNone = 0_i64
      HintRange = 1_i64
      HintRangeStep = 2_i64
      HintEnum = 3_i64
      HintMax = 4_i64
    end
    def set_hint(hint : Hint | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_set_hint
      val_0 = hint.is_a?(Int) ? hint.to_i64 : hint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hint() : Hint
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_get_hint
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Hint)
    end
    def set_min(value : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_set_min
      val_0 = value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_min() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_get_min
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_max(value : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_set_max
      val_0 = value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_max() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_get_max
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_step(value : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_set_step
      val_0 = value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_step() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_get_step
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_enum_names(names : Godot::PackedStringArray | ::Array(String)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_set_enum_names
      pba_0 = Bridge.make_packed_array(34, names)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(34, pba_0)
      end
    end
    def get_enum_names() : Godot::PackedStringArray
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_get_enum_names
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(34, ret_buf.to_unsafe.as(Void*), Godot::PackedStringArray, destroy: true)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_set_default_value
      val_0 = value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeIntParameter.mb_get_default_value
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `hint` getter
    def hint
      get_hint
    end
    # Property `hint` setter
    def hint=(val : Int | Enum)
      set_hint(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `min` getter
    def min
      get_min
    end
    # Property `min` setter
    def min=(val : Int | Enum)
      set_min(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `max` getter
    def max
      get_max
    end
    # Property `max` setter
    def max=(val : Int | Enum)
      set_max(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `step` getter
    def step
      get_step
    end
    # Property `step` setter
    def step=(val : Int | Enum)
      set_step(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `enum_names` getter
    def enum_names
      get_enum_names
    end
    # Property `enum_names` setter
    def enum_names=(val)
      set_enum_names(val)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val : Int | Enum)
      set_default_value(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeIs
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIs", "set_function", 1438374690_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeIs", "get_function", 580678557_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeIs < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncIsInf = 0_i64
      FuncIsNan = 1_i64
      FuncMax = 2_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeIs.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeIs.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeLinearSceneDepth < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeMix
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeMix", "set_op_type", 3397501671_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeMix", "get_op_type", 4013957297_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeMix < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeScalar = 0_i64
      OpTypeVector2d = 1_i64
      OpTypeVector2dScalar = 2_i64
      OpTypeVector3d = 3_i64
      OpTypeVector3dScalar = 4_i64
      OpTypeVector4d = 5_i64
      OpTypeVector4dScalar = 6_i64
      OpTypeMax = 7_i64
    end
    def set_op_type(op_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeMix.mb_set_op_type
      val_0 = op_type.is_a?(Int) ? op_type.to_i64 : op_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeMix.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeMultiplyAdd
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeMultiplyAdd", "set_op_type", 1409862380_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeMultiplyAdd", "get_op_type", 2823201991_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeMultiplyAdd < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeScalar = 0_i64
      OpTypeVector2d = 1_i64
      OpTypeVector3d = 2_i64
      OpTypeVector4d = 3_i64
      OpTypeMax = 4_i64
    end
    def set_op_type(get_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeMultiplyAdd.mb_set_op_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeMultiplyAdd.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeOuterProduct < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeOutput < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeParameterRef
      @@mb_set_parameter_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_parameter_name : Void*
        addr = @@mb_set_parameter_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameterRef", "set_parameter_name", 83702148_i64)
        @@mb_set_parameter_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_parameter_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_parameter_name : Void*
        addr = @@mb_get_parameter_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParameterRef", "get_parameter_name", 201670096_i64)
        @@mb_get_parameter_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParameterRef < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_parameter_name(name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeParameterRef.mb_set_parameter_name
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_parameter_name() : String
      godot_call_str("get_parameter_name")
    end
    # Property `parameter_name` getter
    def parameter_name
      get_parameter_name
    end
    # Property `parameter_name` setter
    def parameter_name=(val)
      set_parameter_name(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeParticleAccelerator
      @@mb_set_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_mode : Void*
        addr = @@mb_set_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleAccelerator", "set_mode", 3457585749_i64)
        @@mb_set_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_mode : Void*
        addr = @@mb_get_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleAccelerator", "get_mode", 2660365633_i64)
        @@mb_get_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParticleAccelerator < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Mode : Int64
      ModeLinear = 0_i64
      ModeRadial = 1_i64
      ModeTangential = 2_i64
      ModeMax = 3_i64
    end
    def set_mode(mode : Mode | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleAccelerator.mb_set_mode
      val_0 = mode.is_a?(Int) ? mode.to_i64 : mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_mode() : Mode
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleAccelerator.mb_get_mode
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Mode)
    end
    # Property `mode` getter
    def mode
      get_mode
    end
    # Property `mode` setter
    def mode=(val : Int | Enum)
      set_mode(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeParticleEmitter
      @@mb_set_mode_2d : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_mode_2d : Void*
        addr = @@mb_set_mode_2d
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleEmitter", "set_mode_2d", 2586408642_i64)
        @@mb_set_mode_2d = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_mode_2d : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_mode_2d : Void*
        addr = @@mb_is_mode_2d
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleEmitter", "is_mode_2d", 36873697_i64)
        @@mb_is_mode_2d = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParticleEmitter < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_mode_2d(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleEmitter.mb_set_mode_2d
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_mode_2d() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleEmitter.mb_is_mode_2d
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_mode_2d`
    def is_mode_2d?() : Bool
      is_mode_2d()
    end
    # Predicate alias for `is_mode_2d`
    def mode_2d?() : Bool
      is_mode_2d()
    end
    # Property `mode_2d` getter
    def mode_2d
      is_mode_2d
    end
    # Property `mode_2d` setter
    def mode_2d=(val)
      set_mode_2d(val)
    end
  end
  class VisualShaderNodeParticleBoxEmitter < Godot::VisualShaderNodeParticleEmitter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeParticleConeVelocity < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeParticleEmit
      @@mb_set_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_flags : Void*
        addr = @@mb_set_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleEmit", "set_flags", 3960756792_i64)
        @@mb_set_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_flags : Void*
        addr = @@mb_get_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleEmit", "get_flags", 171277835_i64)
        @@mb_get_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParticleEmit < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum EmitFlags : Int64
      EmitFlagPosition = 1_i64
      EmitFlagRotScale = 2_i64
      EmitFlagVelocity = 4_i64
      EmitFlagColor = 8_i64
      EmitFlagCustom = 16_i64
    end
    def set_flags(flags : EmitFlags | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleEmit.mb_set_flags
      val_0 = flags.is_a?(Int) ? flags.to_i64 : flags.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_flags() : EmitFlags
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleEmit.mb_get_flags
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, EmitFlags)
    end
    # Property `flags` getter
    def flags
      get_flags
    end
    # Property `flags` setter
    def flags=(val : Int | Enum)
      set_flags(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeParticleMeshEmitter
      @@mb_set_mesh : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_mesh : Void*
        addr = @@mb_set_mesh
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMeshEmitter", "set_mesh", 194775623_i64)
        @@mb_set_mesh = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_mesh : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_mesh : Void*
        addr = @@mb_get_mesh
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMeshEmitter", "get_mesh", 1808005922_i64)
        @@mb_get_mesh = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_use_all_surfaces : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_use_all_surfaces : Void*
        addr = @@mb_set_use_all_surfaces
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMeshEmitter", "set_use_all_surfaces", 2586408642_i64)
        @@mb_set_use_all_surfaces = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_use_all_surfaces : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_use_all_surfaces : Void*
        addr = @@mb_is_use_all_surfaces
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMeshEmitter", "is_use_all_surfaces", 36873697_i64)
        @@mb_is_use_all_surfaces = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_surface_index : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_surface_index : Void*
        addr = @@mb_set_surface_index
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMeshEmitter", "set_surface_index", 1286410249_i64)
        @@mb_set_surface_index = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_surface_index : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_surface_index : Void*
        addr = @@mb_get_surface_index
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMeshEmitter", "get_surface_index", 3905245786_i64)
        @@mb_get_surface_index = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParticleMeshEmitter < Godot::VisualShaderNodeParticleEmitter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_mesh(mesh : Mesh?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMeshEmitter.mb_set_mesh
      arg_ptr_0 = mesh ? mesh.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_mesh() : Mesh
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMeshEmitter.mb_get_mesh
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Mesh)
    end
    # Nil-safe live accessor for `get_mesh` (returns `nil` when null or freed)
    def get_mesh?() : Mesh?
      get_mesh().if_alive
    end
    # Nil-safe shorthand accessor for `get_mesh?`
    def mesh? : Mesh?
      get_mesh?
    end
    def set_use_all_surfaces(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMeshEmitter.mb_set_use_all_surfaces
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_use_all_surfaces() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMeshEmitter.mb_is_use_all_surfaces
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_use_all_surfaces`
    def is_use_all_surfaces?() : Bool
      is_use_all_surfaces()
    end
    # Predicate alias for `is_use_all_surfaces`
    def use_all_surfaces?() : Bool
      is_use_all_surfaces()
    end
    def set_surface_index(surface_index : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMeshEmitter.mb_set_surface_index
      val_0 = surface_index.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_surface_index() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMeshEmitter.mb_get_surface_index
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `mesh` getter
    def mesh
      get_mesh
    end
    # Property `mesh` setter
    def mesh=(val)
      set_mesh(val)
    end
    # Property `use_all_surfaces` getter
    def use_all_surfaces
      is_use_all_surfaces
    end
    # Property `use_all_surfaces` setter
    def use_all_surfaces=(val)
      set_use_all_surfaces(val)
    end
    # Property `surface_index` getter
    def surface_index
      get_surface_index
    end
    # Property `surface_index` setter
    def surface_index=(val : Int | Enum)
      set_surface_index(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeParticleMultiplyByAxisAngle
      @@mb_set_degrees_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_degrees_mode : Void*
        addr = @@mb_set_degrees_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMultiplyByAxisAngle", "set_degrees_mode", 2586408642_i64)
        @@mb_set_degrees_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_degrees_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_degrees_mode : Void*
        addr = @@mb_is_degrees_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleMultiplyByAxisAngle", "is_degrees_mode", 36873697_i64)
        @@mb_is_degrees_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParticleMultiplyByAxisAngle < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_degrees_mode(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMultiplyByAxisAngle.mb_set_degrees_mode
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_degrees_mode() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleMultiplyByAxisAngle.mb_is_degrees_mode
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_degrees_mode`
    def is_degrees_mode?() : Bool
      is_degrees_mode()
    end
    # Predicate alias for `is_degrees_mode`
    def degrees_mode?() : Bool
      is_degrees_mode()
    end
    # Property `degrees_mode` getter
    def degrees_mode
      is_degrees_mode
    end
    # Property `degrees_mode` setter
    def degrees_mode=(val)
      set_degrees_mode(val)
    end
  end
  class VisualShaderNodeParticleOutput < Godot::VisualShaderNodeOutput
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeParticleRandomness
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleRandomness", "set_op_type", 2060089061_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeParticleRandomness", "get_op_type", 3597061078_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeParticleRandomness < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeScalar = 0_i64
      OpTypeVector2d = 1_i64
      OpTypeVector3d = 2_i64
      OpTypeVector4d = 3_i64
      OpTypeMax = 4_i64
    end
    def set_op_type(get_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleRandomness.mb_set_op_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeParticleRandomness.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeParticleRingEmitter < Godot::VisualShaderNodeParticleEmitter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeParticleSphereEmitter < Godot::VisualShaderNodeParticleEmitter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeProximityFade < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeRandomRange < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeRemap
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeRemap", "set_op_type", 1703697889_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeRemap", "get_op_type", 1678380563_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeRemap < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeScalar = 0_i64
      OpTypeVector2d = 1_i64
      OpTypeVector2dScalar = 2_i64
      OpTypeVector3d = 3_i64
      OpTypeVector3dScalar = 4_i64
      OpTypeVector4d = 5_i64
      OpTypeVector4dScalar = 6_i64
      OpTypeMax = 7_i64
    end
    def set_op_type(op_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeRemap.mb_set_op_type
      val_0 = op_type.is_a?(Int) ? op_type.to_i64 : op_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeRemap.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeReroute
      @@mb_get_port_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_port_type : Void*
        addr = @@mb_get_port_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeReroute", "get_port_type", 1287173294_i64)
        @@mb_get_port_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeReroute < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_port_type() : Godot::VisualShaderNode::PortType
      mb = ::Godot::MethodBinds::VisualShaderNodeReroute.mb_get_port_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::VisualShaderNode::PortType)
    end
    # Property `port_type` getter
    def port_type
      get_port_type
    end
  end
  class VisualShaderNodeRotationByAxis < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeSDFRaymarch < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeSDFToScreenUV < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeSample3D
      @@mb_set_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_source : Void*
        addr = @@mb_set_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeSample3D", "set_source", 3315130991_i64)
        @@mb_set_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_source : Void*
        addr = @@mb_get_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeSample3D", "get_source", 1079494121_i64)
        @@mb_get_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeSample3D < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Source : Int64
      SourceTexture = 0_i64
      SourcePort = 1_i64
      SourceMax = 2_i64
    end
    def set_source(value : Source | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeSample3D.mb_set_source
      val_0 = value.is_a?(Int) ? value.to_i64 : value.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_source() : Source
      mb = ::Godot::MethodBinds::VisualShaderNodeSample3D.mb_get_source
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Source)
    end
    # Property `source` getter
    def source
      get_source
    end
    # Property `source` setter
    def source=(val : Int | Enum)
      set_source(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeScreenNormalWorldSpace < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeScreenUVToSDF < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeSmoothStep
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeSmoothStep", "set_op_type", 2427426148_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeSmoothStep", "get_op_type", 359640855_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeSmoothStep < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeScalar = 0_i64
      OpTypeVector2d = 1_i64
      OpTypeVector2dScalar = 2_i64
      OpTypeVector3d = 3_i64
      OpTypeVector3dScalar = 4_i64
      OpTypeVector4d = 5_i64
      OpTypeVector4dScalar = 6_i64
      OpTypeMax = 7_i64
    end
    def set_op_type(op_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeSmoothStep.mb_set_op_type
      val_0 = op_type.is_a?(Int) ? op_type.to_i64 : op_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeSmoothStep.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeStep
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeStep", "set_op_type", 715172489_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeStep", "get_op_type", 3274022781_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeStep < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeScalar = 0_i64
      OpTypeVector2d = 1_i64
      OpTypeVector2dScalar = 2_i64
      OpTypeVector3d = 3_i64
      OpTypeVector3dScalar = 4_i64
      OpTypeVector4d = 5_i64
      OpTypeVector4dScalar = 6_i64
      OpTypeMax = 7_i64
    end
    def set_op_type(op_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeStep.mb_set_op_type
      val_0 = op_type.is_a?(Int) ? op_type.to_i64 : op_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeStep.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeSwitch
      @@mb_set_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_op_type : Void*
        addr = @@mb_set_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeSwitch", "set_op_type", 510471861_i64)
        @@mb_set_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_op_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_op_type : Void*
        addr = @@mb_get_op_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeSwitch", "get_op_type", 2517845071_i64)
        @@mb_get_op_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeSwitch < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum OpType : Int64
      OpTypeFloat = 0_i64
      OpTypeInt = 1_i64
      OpTypeUint = 2_i64
      OpTypeVector2d = 3_i64
      OpTypeVector3d = 4_i64
      OpTypeVector4d = 5_i64
      OpTypeBoolean = 6_i64
      OpTypeTransform = 7_i64
      OpTypeMax = 8_i64
    end
    def set_op_type(get_type : OpType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeSwitch.mb_set_op_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_op_type() : OpType
      mb = ::Godot::MethodBinds::VisualShaderNodeSwitch.mb_get_op_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, OpType)
    end
    # Property `op_type` getter
    def op_type
      get_op_type
    end
    # Property `op_type` setter
    def op_type=(val : Int | Enum)
      set_op_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeTexture
      @@mb_set_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_source : Void*
        addr = @@mb_set_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture", "set_source", 905262939_i64)
        @@mb_set_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_source : Void*
        addr = @@mb_get_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture", "get_source", 2896297444_i64)
        @@mb_get_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture : Void*
        addr = @@mb_set_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture", "set_texture", 4051416890_i64)
        @@mb_set_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture : Void*
        addr = @@mb_get_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture", "get_texture", 3635182373_i64)
        @@mb_get_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_texture_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture_type : Void*
        addr = @@mb_set_texture_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture", "set_texture_type", 986314081_i64)
        @@mb_set_texture_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture_type : Void*
        addr = @@mb_get_texture_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture", "get_texture_type", 3290430153_i64)
        @@mb_get_texture_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTexture < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Source : Int64
      SourceTexture = 0_i64
      SourceScreen = 1_i64
      Source2dTexture = 2_i64
      Source2dNormal = 3_i64
      SourceDepth = 4_i64
      SourcePort = 5_i64
      Source3dNormal = 6_i64
      SourceRoughness = 7_i64
      SourceMax = 8_i64
    end
    enum TextureType : Int64
      TypeData = 0_i64
      TypeColor = 1_i64
      TypeNormalMap = 2_i64
      TypeMax = 3_i64
    end
    def set_source(value : Source | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture.mb_set_source
      val_0 = value.is_a?(Int) ? value.to_i64 : value.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_source() : Source
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture.mb_get_source
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Source)
    end
    def set_texture(value : Texture2D?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture.mb_set_texture
      arg_ptr_0 = value ? value.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture() : Texture2D
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture.mb_get_texture
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Texture2D)
    end
    # Nil-safe live accessor for `get_texture` (returns `nil` when null or freed)
    def get_texture?() : Texture2D?
      get_texture().if_alive
    end
    # Nil-safe shorthand accessor for `get_texture?`
    def texture? : Texture2D?
      get_texture?
    end
    def set_texture_type(value : TextureType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture.mb_set_texture_type
      val_0 = value.is_a?(Int) ? value.to_i64 : value.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture_type() : TextureType
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture.mb_get_texture_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, TextureType)
    end
    # Property `source` getter
    def source
      get_source
    end
    # Property `source` setter
    def source=(val : Int | Enum)
      set_source(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `texture` getter
    def texture
      get_texture
    end
    # Property `texture` setter
    def texture=(val)
      set_texture(val)
    end
    # Property `texture_type` getter
    def texture_type
      get_texture_type
    end
    # Property `texture_type` setter
    def texture_type=(val : Int | Enum)
      set_texture_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeTexture2DArray
      @@mb_set_texture_array : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture_array : Void*
        addr = @@mb_set_texture_array
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture2DArray", "set_texture_array", 1278366092_i64)
        @@mb_set_texture_array = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture_array : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture_array : Void*
        addr = @@mb_get_texture_array
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture2DArray", "get_texture_array", 3984243839_i64)
        @@mb_get_texture_array = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTexture2DArray < Godot::VisualShaderNodeSample3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_texture_array(value : TextureLayered?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture2DArray.mb_set_texture_array
      arg_ptr_0 = value ? value.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture_array() : TextureLayered
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture2DArray.mb_get_texture_array
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, TextureLayered)
    end
    # Nil-safe live accessor for `get_texture_array` (returns `nil` when null or freed)
    def get_texture_array?() : TextureLayered?
      get_texture_array().if_alive
    end
    # Nil-safe shorthand accessor for `get_texture_array?`
    def texture_array? : TextureLayered?
      get_texture_array?
    end
    # Property `texture_array` getter
    def texture_array
      get_texture_array
    end
    # Property `texture_array` setter
    def texture_array=(val)
      set_texture_array(val)
    end
  end
  class VisualShaderNodeTexture2DArrayParameter < Godot::VisualShaderNodeTextureParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeTexture2DParameter < Godot::VisualShaderNodeTextureParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeTexture3D
      @@mb_set_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_texture : Void*
        addr = @@mb_set_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture3D", "set_texture", 1188404210_i64)
        @@mb_set_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_texture : Void*
        addr = @@mb_get_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTexture3D", "get_texture", 373985333_i64)
        @@mb_get_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTexture3D < Godot::VisualShaderNodeSample3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_texture(value : Texture3D?) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture3D.mb_set_texture
      arg_ptr_0 = value ? value.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_texture() : Texture3D
      mb = ::Godot::MethodBinds::VisualShaderNodeTexture3D.mb_get_texture
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Texture3D)
    end
    # Nil-safe live accessor for `get_texture` (returns `nil` when null or freed)
    def get_texture?() : Texture3D?
      get_texture().if_alive
    end
    # Nil-safe shorthand accessor for `get_texture?`
    def texture? : Texture3D?
      get_texture?
    end
    # Property `texture` getter
    def texture
      get_texture
    end
    # Property `texture` setter
    def texture=(val)
      set_texture(val)
    end
  end
  class VisualShaderNodeTexture3DParameter < Godot::VisualShaderNodeTextureParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeTextureParameterTriplanar < Godot::VisualShaderNodeTextureParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeTextureSDF < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeTextureSDFNormal < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeTransformCompose < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeTransformConstant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformConstant", "set_constant", 2952846383_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformConstant", "get_constant", 3229777777_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTransformConstant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Transform3D) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformConstant.mb_set_constant
      val_0 = constant
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Transform3D
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformConstant.mb_get_constant
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val)
      set_constant(val)
    end
  end
  class VisualShaderNodeTransformDecompose < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeTransformFunc
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformFunc", "set_function", 2900990409_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformFunc", "get_function", 2839926569_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTransformFunc < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncInverse = 0_i64
      FuncTranspose = 1_i64
      FuncMax = 2_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeTransformOp
      @@mb_set_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_operator : Void*
        addr = @@mb_set_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformOp", "set_operator", 2287310733_i64)
        @@mb_set_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_operator : Void*
        addr = @@mb_get_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformOp", "get_operator", 1238663601_i64)
        @@mb_get_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTransformOp < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Operator : Int64
      OpAxb = 0_i64
      OpBxa = 1_i64
      OpAxbComp = 2_i64
      OpBxaComp = 3_i64
      OpAdd = 4_i64
      OpAMinusB = 5_i64
      OpBMinusA = 6_i64
      OpADivB = 7_i64
      OpBDivA = 8_i64
      OpMax = 9_i64
    end
    def set_operator(op : Operator | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformOp.mb_set_operator
      val_0 = op.is_a?(Int) ? op.to_i64 : op.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_operator() : Operator
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformOp.mb_get_operator
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Operator)
    end
    # Property `operator` getter
    def operator
      get_operator
    end
    # Property `operator` setter
    def operator=(val : Int | Enum)
      set_operator(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeTransformParameter
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformParameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformParameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformParameter", "set_default_value", 2952846383_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformParameter", "get_default_value", 3229777777_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTransformParameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformParameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformParameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Transform3D) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformParameter.mb_set_default_value
      val_0 = value
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Transform3D
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformParameter.mb_get_default_value
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val)
      set_default_value(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeTransformVecMult
      @@mb_set_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_operator : Void*
        addr = @@mb_set_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformVecMult", "set_operator", 1785665912_i64)
        @@mb_set_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_operator : Void*
        addr = @@mb_get_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeTransformVecMult", "get_operator", 1622088722_i64)
        @@mb_get_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeTransformVecMult < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Operator : Int64
      OpAxb = 0_i64
      OpBxa = 1_i64
      Op3x3Axb = 2_i64
      Op3x3Bxa = 3_i64
      OpMax = 4_i64
    end
    def set_operator(op : Operator | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformVecMult.mb_set_operator
      val_0 = op.is_a?(Int) ? op.to_i64 : op.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_operator() : Operator
      mb = ::Godot::MethodBinds::VisualShaderNodeTransformVecMult.mb_get_operator
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Operator)
    end
    # Property `operator` getter
    def operator
      get_operator
    end
    # Property `operator` setter
    def operator=(val : Int | Enum)
      set_operator(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeUIntConstant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntConstant", "set_constant", 1286410249_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntConstant", "get_constant", 3905245786_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeUIntConstant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntConstant.mb_set_constant
      val_0 = constant.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntConstant.mb_get_constant
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val : Int | Enum)
      set_constant(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeUIntFunc
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntFunc", "set_function", 2273148961_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntFunc", "get_function", 4187123296_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeUIntFunc < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncNegate = 0_i64
      FuncBitwiseNot = 1_i64
      FuncMax = 2_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeUIntOp
      @@mb_set_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_operator : Void*
        addr = @@mb_set_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntOp", "set_operator", 3463048345_i64)
        @@mb_set_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_operator : Void*
        addr = @@mb_get_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntOp", "get_operator", 256631461_i64)
        @@mb_get_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeUIntOp < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Operator : Int64
      OpAdd = 0_i64
      OpSub = 1_i64
      OpMul = 2_i64
      OpDiv = 3_i64
      OpMod = 4_i64
      OpMax = 5_i64
      OpMin = 6_i64
      OpBitwiseAnd = 7_i64
      OpBitwiseOr = 8_i64
      OpBitwiseXor = 9_i64
      OpBitwiseLeftShift = 10_i64
      OpBitwiseRightShift = 11_i64
      OpEnumSize = 12_i64
    end
    def set_operator(op : Operator | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntOp.mb_set_operator
      val_0 = op.is_a?(Int) ? op.to_i64 : op.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_operator() : Operator
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntOp.mb_get_operator
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Operator)
    end
    # Property `operator` getter
    def operator
      get_operator
    end
    # Property `operator` setter
    def operator=(val : Int | Enum)
      set_operator(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeUIntParameter
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntParameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntParameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntParameter", "set_default_value", 1286410249_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUIntParameter", "get_default_value", 3905245786_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeUIntParameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntParameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntParameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Int64) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntParameter.mb_set_default_value
      val_0 = value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Int64
      mb = ::Godot::MethodBinds::VisualShaderNodeUIntParameter.mb_get_default_value
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val : Int | Enum)
      set_default_value(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module VisualShaderNodeUVFunc
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUVFunc", "set_function", 765791915_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeUVFunc", "get_function", 3772902164_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeUVFunc < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncPanning = 0_i64
      FuncScaling = 1_i64
      FuncMax = 2_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeUVFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeUVFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeUVPolarCoord < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeVarying
      @@mb_set_varying_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_varying_name : Void*
        addr = @@mb_set_varying_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVarying", "set_varying_name", 83702148_i64)
        @@mb_set_varying_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_varying_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_varying_name : Void*
        addr = @@mb_get_varying_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVarying", "get_varying_name", 201670096_i64)
        @@mb_get_varying_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_varying_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_varying_type : Void*
        addr = @@mb_set_varying_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVarying", "set_varying_type", 3565867981_i64)
        @@mb_set_varying_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_varying_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_varying_type : Void*
        addr = @@mb_get_varying_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVarying", "get_varying_type", 523183580_i64)
        @@mb_get_varying_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVarying < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_varying_name(name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VisualShaderNodeVarying.mb_set_varying_name
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_varying_name() : String
      godot_call_str("get_varying_name")
    end
    def set_varying_type(get_type : Godot::VisualShader::VaryingType | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVarying.mb_set_varying_type
      val_0 = get_type.is_a?(Int) ? get_type.to_i64 : get_type.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_varying_type() : Godot::VisualShader::VaryingType
      mb = ::Godot::MethodBinds::VisualShaderNodeVarying.mb_get_varying_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::VisualShader::VaryingType)
    end
    # Property `varying_name` getter
    def varying_name
      get_varying_name
    end
    # Property `varying_name` setter
    def varying_name=(val)
      set_varying_name(val)
    end
    # Property `varying_type` getter
    def varying_type
      get_varying_type
    end
    # Property `varying_type` setter
    def varying_type=(val : Int | Enum)
      set_varying_type(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeVaryingGetter < Godot::VisualShaderNodeVarying
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeVaryingSetter < Godot::VisualShaderNodeVarying
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeVec2Constant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec2Constant", "set_constant", 743155724_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec2Constant", "get_constant", 3341600327_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVec2Constant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Vector2) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec2Constant.mb_set_constant
      val_0 = constant
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Vector2
      mb = ::Godot::MethodBinds::VisualShaderNodeVec2Constant.mb_get_constant
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector2)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val)
      set_constant(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeVec2Parameter
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec2Parameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec2Parameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec2Parameter", "set_default_value", 743155724_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec2Parameter", "get_default_value", 3341600327_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVec2Parameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec2Parameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeVec2Parameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Vector2) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec2Parameter.mb_set_default_value
      val_0 = value
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Vector2
      mb = ::Godot::MethodBinds::VisualShaderNodeVec2Parameter.mb_get_default_value
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector2)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val)
      set_default_value(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeVec3Constant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec3Constant", "set_constant", 3460891852_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec3Constant", "get_constant", 3360562783_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVec3Constant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Vector3) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec3Constant.mb_set_constant
      val_0 = constant
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Vector3
      mb = ::Godot::MethodBinds::VisualShaderNodeVec3Constant.mb_get_constant
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val)
      set_constant(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeVec3Parameter
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec3Parameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec3Parameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec3Parameter", "set_default_value", 3460891852_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec3Parameter", "get_default_value", 3360562783_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVec3Parameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec3Parameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeVec3Parameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Vector3) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec3Parameter.mb_set_default_value
      val_0 = value
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Vector3
      mb = ::Godot::MethodBinds::VisualShaderNodeVec3Parameter.mb_get_default_value
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val)
      set_default_value(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeVec4Constant
      @@mb_set_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_constant : Void*
        addr = @@mb_set_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec4Constant", "set_constant", 1727505552_i64)
        @@mb_set_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_constant : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_constant : Void*
        addr = @@mb_get_constant
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec4Constant", "get_constant", 1222331677_i64)
        @@mb_get_constant = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVec4Constant < Godot::VisualShaderNodeConstant
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_constant(constant : Quaternion) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec4Constant.mb_set_constant
      val_0 = constant
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_constant() : Quaternion
      mb = ::Godot::MethodBinds::VisualShaderNodeVec4Constant.mb_get_constant
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Quaternion)
    end
    # Property `constant` getter
    def constant
      get_constant
    end
    # Property `constant` setter
    def constant=(val)
      set_constant(val)
    end
  end
  module MethodBinds
    module VisualShaderNodeVec4Parameter
      @@mb_set_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value_enabled : Void*
        addr = @@mb_set_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec4Parameter", "set_default_value_enabled", 2586408642_i64)
        @@mb_set_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_default_value_enabled : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_default_value_enabled : Void*
        addr = @@mb_is_default_value_enabled
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec4Parameter", "is_default_value_enabled", 36873697_i64)
        @@mb_is_default_value_enabled = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_value : Void*
        addr = @@mb_set_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec4Parameter", "set_default_value", 643568085_i64)
        @@mb_set_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_default_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_default_value : Void*
        addr = @@mb_get_default_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVec4Parameter", "get_default_value", 2435802345_i64)
        @@mb_get_default_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVec4Parameter < Godot::VisualShaderNodeParameter
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_default_value_enabled(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec4Parameter.mb_set_default_value_enabled
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_default_value_enabled() : Bool
      mb = ::Godot::MethodBinds::VisualShaderNodeVec4Parameter.mb_is_default_value_enabled
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_default_value_enabled`
    def is_default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    # Predicate alias for `is_default_value_enabled`
    def default_value_enabled?() : Bool
      is_default_value_enabled()
    end
    def set_default_value(value : Vector4) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVec4Parameter.mb_set_default_value
      val_0 = value
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_default_value() : Vector4
      mb = ::Godot::MethodBinds::VisualShaderNodeVec4Parameter.mb_get_default_value
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector4)
    end
    # Property `default_value_enabled` getter
    def default_value_enabled
      is_default_value_enabled
    end
    # Property `default_value_enabled` setter
    def default_value_enabled=(val)
      set_default_value_enabled(val)
    end
    # Property `default_value` getter
    def default_value
      get_default_value
    end
    # Property `default_value` setter
    def default_value=(val)
      set_default_value(val)
    end
  end
  class VisualShaderNodeVectorCompose < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeVectorDecompose < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeVectorDistance < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeVectorFunc
      @@mb_set_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_function : Void*
        addr = @@mb_set_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVectorFunc", "set_function", 629964457_i64)
        @@mb_set_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_function : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_function : Void*
        addr = @@mb_get_function
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVectorFunc", "get_function", 4047776843_i64)
        @@mb_get_function = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVectorFunc < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Function : Int64
      FuncNormalize = 0_i64
      FuncSaturate = 1_i64
      FuncNegate = 2_i64
      FuncReciprocal = 3_i64
      FuncAbs = 4_i64
      FuncAcos = 5_i64
      FuncAcosh = 6_i64
      FuncAsin = 7_i64
      FuncAsinh = 8_i64
      FuncAtan = 9_i64
      FuncAtanh = 10_i64
      FuncCeil = 11_i64
      FuncCos = 12_i64
      FuncCosh = 13_i64
      FuncDegrees = 14_i64
      FuncExp = 15_i64
      FuncExp2 = 16_i64
      FuncFloor = 17_i64
      FuncFract = 18_i64
      FuncInverseSqrt = 19_i64
      FuncLog = 20_i64
      FuncLog2 = 21_i64
      FuncRadians = 22_i64
      FuncRound = 23_i64
      FuncRoundeven = 24_i64
      FuncSign = 25_i64
      FuncSin = 26_i64
      FuncSinh = 27_i64
      FuncSqrt = 28_i64
      FuncTan = 29_i64
      FuncTanh = 30_i64
      FuncTrunc = 31_i64
      FuncOneminus = 32_i64
      FuncMax = 33_i64
    end
    def set_function(func : Function | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVectorFunc.mb_set_function
      val_0 = func.is_a?(Int) ? func.to_i64 : func.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_function() : Function
      mb = ::Godot::MethodBinds::VisualShaderNodeVectorFunc.mb_get_function
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Function)
    end
    # Property `function` getter
    def function
      get_function
    end
    # Property `function` setter
    def function=(val : Int | Enum)
      set_function(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeVectorLen < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VisualShaderNodeVectorOp
      @@mb_set_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_operator : Void*
        addr = @@mb_set_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVectorOp", "set_operator", 3371507302_i64)
        @@mb_set_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_operator : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_operator : Void*
        addr = @@mb_get_operator
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VisualShaderNodeVectorOp", "get_operator", 11793929_i64)
        @@mb_get_operator = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VisualShaderNodeVectorOp < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Operator : Int64
      OpAdd = 0_i64
      OpSub = 1_i64
      OpMul = 2_i64
      OpDiv = 3_i64
      OpMod = 4_i64
      OpPow = 5_i64
      OpMax = 6_i64
      OpMin = 7_i64
      OpCross = 8_i64
      OpAtan2 = 9_i64
      OpReflect = 10_i64
      OpStep = 11_i64
      OpEnumSize = 12_i64
    end
    def set_operator(op : Operator | Int) : Void
      mb = ::Godot::MethodBinds::VisualShaderNodeVectorOp.mb_set_operator
      val_0 = op.is_a?(Int) ? op.to_i64 : op.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_operator() : Operator
      mb = ::Godot::MethodBinds::VisualShaderNodeVectorOp.mb_get_operator
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Operator)
    end
    # Property `operator` getter
    def operator
      get_operator
    end
    # Property `operator` setter
    def operator=(val : Int | Enum)
      set_operator(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class VisualShaderNodeVectorRefract < Godot::VisualShaderNodeVectorBase
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  class VisualShaderNodeWorldPositionFromDepth < Godot::VisualShaderNode
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module VoxelGI
      @@mb_set_probe_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_probe_data : Void*
        addr = @@mb_set_probe_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "set_probe_data", 1637849675_i64)
        @@mb_set_probe_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_probe_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_probe_data : Void*
        addr = @@mb_get_probe_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "get_probe_data", 1730645405_i64)
        @@mb_get_probe_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_subdiv : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_subdiv : Void*
        addr = @@mb_set_subdiv
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "set_subdiv", 2240898472_i64)
        @@mb_set_subdiv = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_subdiv : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_subdiv : Void*
        addr = @@mb_get_subdiv
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "get_subdiv", 4261647950_i64)
        @@mb_get_subdiv = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_size : Void*
        addr = @@mb_set_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "set_size", 3460891852_i64)
        @@mb_set_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_size : Void*
        addr = @@mb_get_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "get_size", 3360562783_i64)
        @@mb_get_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_camera_attributes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_camera_attributes : Void*
        addr = @@mb_set_camera_attributes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "set_camera_attributes", 2817810567_i64)
        @@mb_set_camera_attributes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_camera_attributes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_camera_attributes : Void*
        addr = @@mb_get_camera_attributes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "get_camera_attributes", 3921283215_i64)
        @@mb_get_camera_attributes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_bake : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_bake : Void*
        addr = @@mb_bake
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "bake", 2781551026_i64)
        @@mb_bake = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_debug_bake : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_debug_bake : Void*
        addr = @@mb_debug_bake
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGI", "debug_bake", 3218959716_i64)
        @@mb_debug_bake = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VoxelGI < Godot::VisualInstance3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum Subdiv : Int64
      Subdiv64 = 0_i64
      Subdiv128 = 1_i64
      Subdiv256 = 2_i64
      Subdiv512 = 3_i64
      SubdivMax = 4_i64
    end
    def set_probe_data(data : VoxelGIData?) : Void
      mb = ::Godot::MethodBinds::VoxelGI.mb_set_probe_data
      arg_ptr_0 = data ? data.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_probe_data() : VoxelGIData
      mb = ::Godot::MethodBinds::VoxelGI.mb_get_probe_data
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, VoxelGIData)
    end
    # Nil-safe live accessor for `get_probe_data` (returns `nil` when null or freed)
    def get_probe_data?() : VoxelGIData?
      get_probe_data().if_alive
    end
    # Nil-safe shorthand accessor for `get_probe_data?`
    def probe_data? : VoxelGIData?
      get_probe_data?
    end
    def set_subdiv(subdiv : Subdiv | Int) : Void
      mb = ::Godot::MethodBinds::VoxelGI.mb_set_subdiv
      val_0 = subdiv.is_a?(Int) ? subdiv.to_i64 : subdiv.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_subdiv() : Subdiv
      mb = ::Godot::MethodBinds::VoxelGI.mb_get_subdiv
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Subdiv)
    end
    def set_size(size : Vector3) : Void
      mb = ::Godot::MethodBinds::VoxelGI.mb_set_size
      val_0 = size
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_size() : Vector3
      mb = ::Godot::MethodBinds::VoxelGI.mb_get_size
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    def set_camera_attributes(camera_attributes : CameraAttributes?) : Void
      mb = ::Godot::MethodBinds::VoxelGI.mb_set_camera_attributes
      arg_ptr_0 = camera_attributes ? camera_attributes.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_camera_attributes() : CameraAttributes
      mb = ::Godot::MethodBinds::VoxelGI.mb_get_camera_attributes
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, CameraAttributes)
    end
    # Nil-safe live accessor for `get_camera_attributes` (returns `nil` when null or freed)
    def get_camera_attributes?() : CameraAttributes?
      get_camera_attributes().if_alive
    end
    # Nil-safe shorthand accessor for `get_camera_attributes?`
    def camera_attributes? : CameraAttributes?
      get_camera_attributes?
    end
    def bake(from_node : Node? = nil, create_visual_debug : Bool = false) : Void
      mb = ::Godot::MethodBinds::VoxelGI.mb_bake
      arg_ptr_0 = from_node ? from_node.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      val_1 = create_visual_debug
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def debug_bake() : Void
      mb = ::Godot::MethodBinds::VoxelGI.mb_debug_bake
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `subdiv` getter
    def subdiv
      get_subdiv
    end
    # Property `subdiv` setter
    def subdiv=(val : Int | Enum)
      set_subdiv(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `size` getter
    def size
      get_size
    end
    # Property `size` setter
    def size=(val)
      set_size(val)
    end
    # Property `camera_attributes` getter
    def camera_attributes
      get_camera_attributes
    end
    # Property `camera_attributes` setter
    def camera_attributes=(val)
      set_camera_attributes(val)
    end
    # Property `data` getter
    def data
      get_probe_data
    end
    # Nil-safe property `data` accessor (returns `nil` when null or freed)
    def data? : VoxelGIData?
      data.if_alive
    end
    # Property `data` setter
    def data=(val)
      set_probe_data(val)
    end
  end
  module MethodBinds
    module VoxelGIData
      @@mb_allocate : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_allocate : Void*
        addr = @@mb_allocate
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "allocate", 4041601946_i64)
        @@mb_allocate = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_bounds : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_bounds : Void*
        addr = @@mb_get_bounds
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_bounds", 1068685055_i64)
        @@mb_get_bounds = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_octree_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_octree_size : Void*
        addr = @@mb_get_octree_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_octree_size", 3360562783_i64)
        @@mb_get_octree_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_to_cell_xform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_to_cell_xform : Void*
        addr = @@mb_get_to_cell_xform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_to_cell_xform", 3229777777_i64)
        @@mb_get_to_cell_xform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_octree_cells : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_octree_cells : Void*
        addr = @@mb_get_octree_cells
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_octree_cells", 2362200018_i64)
        @@mb_get_octree_cells = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_data_cells : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_data_cells : Void*
        addr = @@mb_get_data_cells
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_data_cells", 2362200018_i64)
        @@mb_get_data_cells = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_level_counts : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_level_counts : Void*
        addr = @@mb_get_level_counts
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_level_counts", 1930428628_i64)
        @@mb_get_level_counts = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_dynamic_range : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_dynamic_range : Void*
        addr = @@mb_set_dynamic_range
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "set_dynamic_range", 373806689_i64)
        @@mb_set_dynamic_range = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_dynamic_range : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_dynamic_range : Void*
        addr = @@mb_get_dynamic_range
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_dynamic_range", 1740695150_i64)
        @@mb_get_dynamic_range = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_energy : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_energy : Void*
        addr = @@mb_set_energy
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "set_energy", 373806689_i64)
        @@mb_set_energy = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_energy : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_energy : Void*
        addr = @@mb_get_energy
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_energy", 1740695150_i64)
        @@mb_get_energy = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_bias : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_bias : Void*
        addr = @@mb_set_bias
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "set_bias", 373806689_i64)
        @@mb_set_bias = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_bias : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_bias : Void*
        addr = @@mb_get_bias
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_bias", 1740695150_i64)
        @@mb_get_bias = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_normal_bias : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_normal_bias : Void*
        addr = @@mb_set_normal_bias
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "set_normal_bias", 373806689_i64)
        @@mb_set_normal_bias = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_normal_bias : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_normal_bias : Void*
        addr = @@mb_get_normal_bias
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_normal_bias", 1740695150_i64)
        @@mb_get_normal_bias = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_propagation : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_propagation : Void*
        addr = @@mb_set_propagation
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "set_propagation", 373806689_i64)
        @@mb_set_propagation = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_propagation : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_propagation : Void*
        addr = @@mb_get_propagation
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "get_propagation", 1740695150_i64)
        @@mb_get_propagation = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_interior : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_interior : Void*
        addr = @@mb_set_interior
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "set_interior", 2586408642_i64)
        @@mb_set_interior = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_interior : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_interior : Void*
        addr = @@mb_is_interior
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "is_interior", 36873697_i64)
        @@mb_is_interior = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_use_two_bounces : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_use_two_bounces : Void*
        addr = @@mb_set_use_two_bounces
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "set_use_two_bounces", 2586408642_i64)
        @@mb_set_use_two_bounces = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_using_two_bounces : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_using_two_bounces : Void*
        addr = @@mb_is_using_two_bounces
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("VoxelGIData", "is_using_two_bounces", 36873697_i64)
        @@mb_is_using_two_bounces = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class VoxelGIData < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def godot_allocate(to_cell_xform : Transform3D, aabb : AABB, octree_size : Vector3, octree_cells : Godot::PackedByteArray | Bytes | ::Array(UInt8), data_cells : Godot::PackedByteArray | Bytes | ::Array(UInt8), distance_field : Godot::PackedByteArray | Bytes | ::Array(UInt8), level_counts : Godot::PackedInt32Array | ::Array(Int32)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::VoxelGIData.mb_allocate
      val_0 = to_cell_xform
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = aabb
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = octree_size
      arg_2 = pointerof(val_2).as(Void*)
      pba_3 = Bridge.make_packed_array(29, octree_cells)
      arg_3 = pba_3
      pba_4 = Bridge.make_packed_array(29, data_cells)
      arg_4 = pba_4
      pba_5 = Bridge.make_packed_array(29, distance_field)
      arg_5 = pba_5
      pba_6 = Bridge.make_packed_array(30, level_counts)
      arg_6 = pba_6
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4, arg_5, arg_6]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(29, pba_3)
        Bridge.free_godot_container(29, pba_4)
        Bridge.free_godot_container(29, pba_5)
        Bridge.free_godot_container(30, pba_6)
      end
    end
    def get_bounds() : AABB
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_bounds
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, AABB)
    end
    def get_octree_size() : Vector3
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_octree_size
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    def get_to_cell_xform() : Transform3D
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_to_cell_xform
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    def get_octree_cells() : Godot::PackedByteArray
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_octree_cells
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(29, ret_buf.to_unsafe.as(Void*), Godot::PackedByteArray, destroy: true)
    end
    def get_data_cells() : Godot::PackedByteArray
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_data_cells
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(29, ret_buf.to_unsafe.as(Void*), Godot::PackedByteArray, destroy: true)
    end
    def get_level_counts() : Godot::PackedInt32Array
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_level_counts
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(30, ret_buf.to_unsafe.as(Void*), Godot::PackedInt32Array, destroy: true)
    end
    def set_dynamic_range(dynamic_range : Float64) : Void
      mb = ::Godot::MethodBinds::VoxelGIData.mb_set_dynamic_range
      val_0 = dynamic_range.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_dynamic_range() : Float64
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_dynamic_range
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_energy(energy : Float64) : Void
      mb = ::Godot::MethodBinds::VoxelGIData.mb_set_energy
      val_0 = energy.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_energy() : Float64
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_energy
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_bias(bias : Float64) : Void
      mb = ::Godot::MethodBinds::VoxelGIData.mb_set_bias
      val_0 = bias.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_bias() : Float64
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_bias
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_normal_bias(bias : Float64) : Void
      mb = ::Godot::MethodBinds::VoxelGIData.mb_set_normal_bias
      val_0 = bias.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_normal_bias() : Float64
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_normal_bias
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_propagation(propagation : Float64) : Void
      mb = ::Godot::MethodBinds::VoxelGIData.mb_set_propagation
      val_0 = propagation.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_propagation() : Float64
      mb = ::Godot::MethodBinds::VoxelGIData.mb_get_propagation
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_interior(interior : Bool) : Void
      mb = ::Godot::MethodBinds::VoxelGIData.mb_set_interior
      val_0 = interior
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_interior() : Bool
      mb = ::Godot::MethodBinds::VoxelGIData.mb_is_interior
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_interior`
    def is_interior?() : Bool
      is_interior()
    end
    # Predicate alias for `is_interior`
    def interior?() : Bool
      is_interior()
    end
    def set_use_two_bounces(enable : Bool) : Void
      mb = ::Godot::MethodBinds::VoxelGIData.mb_set_use_two_bounces
      val_0 = enable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_using_two_bounces() : Bool
      mb = ::Godot::MethodBinds::VoxelGIData.mb_is_using_two_bounces
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_using_two_bounces`
    def is_using_two_bounces?() : Bool
      is_using_two_bounces()
    end
    # Predicate alias for `is_using_two_bounces`
    def using_two_bounces?() : Bool
      is_using_two_bounces()
    end
    # Property `dynamic_range` getter
    def dynamic_range
      get_dynamic_range
    end
    # Property `dynamic_range` setter
    def dynamic_range=(val : Number)
      set_dynamic_range(val.to_f64)
    end
    # Property `energy` getter
    def energy
      get_energy
    end
    # Property `energy` setter
    def energy=(val : Number)
      set_energy(val.to_f64)
    end
    # Property `bias` getter
    def bias
      get_bias
    end
    # Property `bias` setter
    def bias=(val : Number)
      set_bias(val.to_f64)
    end
    # Property `normal_bias` getter
    def normal_bias
      get_normal_bias
    end
    # Property `normal_bias` setter
    def normal_bias=(val : Number)
      set_normal_bias(val.to_f64)
    end
    # Property `propagation` getter
    def propagation
      get_propagation
    end
    # Property `propagation` setter
    def propagation=(val : Number)
      set_propagation(val.to_f64)
    end
    # Property `use_two_bounces` getter
    def use_two_bounces
      is_using_two_bounces
    end
    def use_two_bounces?
      use_two_bounces
    end
    # Property `use_two_bounces` setter
    def use_two_bounces=(val)
      set_use_two_bounces(val)
    end
    # Property `interior` getter
    def interior
      is_interior
    end
    # Property `interior` setter
    def interior=(val)
      set_interior(val)
    end
  end
  module MethodBinds
    module WeakRef
      @@mb_get_ref : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_ref : Void*
        addr = @@mb_get_ref
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WeakRef", "get_ref", 1214101251_i64)
        @@mb_get_ref = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WeakRef < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_ref() : Pointer(Void)
      mb = ::Godot::MethodBinds::WeakRef.mb_get_ref
      ret_var = StaticArray(UInt8, 24).new(0_u8)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_var.to_unsafe.as(Void*))
      Bridge.unpack_variant_return_ptr(ret_var.to_unsafe.as(Void*))
    end
  end
  module MethodBinds
    module WebRTCDataChannel
      @@mb_poll : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_poll : Void*
        addr = @@mb_poll
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "poll", 166280745_i64)
        @@mb_poll = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_close : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_close : Void*
        addr = @@mb_close
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "close", 3218959716_i64)
        @@mb_close = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_was_string_packet : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_was_string_packet : Void*
        addr = @@mb_was_string_packet
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "was_string_packet", 36873697_i64)
        @@mb_was_string_packet = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_write_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_write_mode : Void*
        addr = @@mb_set_write_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "set_write_mode", 1999768052_i64)
        @@mb_set_write_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_write_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_write_mode : Void*
        addr = @@mb_get_write_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_write_mode", 2848495172_i64)
        @@mb_get_write_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_ready_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_ready_state : Void*
        addr = @@mb_get_ready_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_ready_state", 3501143017_i64)
        @@mb_get_ready_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_label : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_label : Void*
        addr = @@mb_get_label
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_label", 201670096_i64)
        @@mb_get_label = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_ordered : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_ordered : Void*
        addr = @@mb_is_ordered
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "is_ordered", 36873697_i64)
        @@mb_is_ordered = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_id : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_id : Void*
        addr = @@mb_get_id
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_id", 3905245786_i64)
        @@mb_get_id = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_max_packet_life_time : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_max_packet_life_time : Void*
        addr = @@mb_get_max_packet_life_time
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_max_packet_life_time", 3905245786_i64)
        @@mb_get_max_packet_life_time = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_max_retransmits : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_max_retransmits : Void*
        addr = @@mb_get_max_retransmits
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_max_retransmits", 3905245786_i64)
        @@mb_get_max_retransmits = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_protocol : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_protocol : Void*
        addr = @@mb_get_protocol
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_protocol", 201670096_i64)
        @@mb_get_protocol = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_negotiated : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_negotiated : Void*
        addr = @@mb_is_negotiated
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "is_negotiated", 36873697_i64)
        @@mb_is_negotiated = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_buffered_amount : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_buffered_amount : Void*
        addr = @@mb_get_buffered_amount
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCDataChannel", "get_buffered_amount", 3905245786_i64)
        @@mb_get_buffered_amount = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WebRTCDataChannel < Godot::PacketPeer
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum WriteMode : Int64
      WriteModeText = 0_i64
      WriteModeBinary = 1_i64
    end
    enum ChannelState : Int64
      StateConnecting = 0_i64
      StateOpen = 1_i64
      StateClosing = 2_i64
      StateClosed = 3_i64
    end
    def poll() : Godot::Error
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_poll
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::Error)
    end
    def close() : Void
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_close
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def was_string_packet() : Bool
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_was_string_packet
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `was_string_packet`
    def was_string_packet?() : Bool
      was_string_packet()
    end
    def set_write_mode(write_mode : WriteMode | Int) : Void
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_set_write_mode
      val_0 = write_mode.is_a?(Int) ? write_mode.to_i64 : write_mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_write_mode() : WriteMode
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_get_write_mode
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, WriteMode)
    end
    def get_ready_state() : ChannelState
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_get_ready_state
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, ChannelState)
    end
    def get_label() : String
      godot_call_str("get_label")
    end
    def is_ordered() : Bool
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_is_ordered
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_ordered`
    def is_ordered?() : Bool
      is_ordered()
    end
    # Predicate alias for `is_ordered`
    def ordered?() : Bool
      is_ordered()
    end
    def get_id() : Int64
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_get_id
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_max_packet_life_time() : Int64
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_get_max_packet_life_time
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_max_retransmits() : Int64
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_get_max_retransmits
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_protocol() : String
      godot_call_str("get_protocol")
    end
    def is_negotiated() : Bool
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_is_negotiated
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_negotiated`
    def is_negotiated?() : Bool
      is_negotiated()
    end
    # Predicate alias for `is_negotiated`
    def negotiated?() : Bool
      is_negotiated()
    end
    def get_buffered_amount() : Int64
      mb = ::Godot::MethodBinds::WebRTCDataChannel.mb_get_buffered_amount
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `write_mode` getter
    def write_mode
      get_write_mode
    end
    # Property `write_mode` setter
    def write_mode=(val : Int | Enum)
      set_write_mode(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  class WebRTCDataChannelExtension < Godot::WebRTCDataChannel
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module WebRTCMultiplayerPeer
      @@mb_create_server : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_server : Void*
        addr = @@mb_create_server
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "create_server", 2865356025_i64)
        @@mb_create_server = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_create_client : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_client : Void*
        addr = @@mb_create_client
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "create_client", 2641732907_i64)
        @@mb_create_client = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_create_mesh : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_mesh : Void*
        addr = @@mb_create_mesh
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "create_mesh", 2641732907_i64)
        @@mb_create_mesh = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_peer : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_peer : Void*
        addr = @@mb_add_peer
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "add_peer", 4078953270_i64)
        @@mb_add_peer = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_peer : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_peer : Void*
        addr = @@mb_remove_peer
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "remove_peer", 1286410249_i64)
        @@mb_remove_peer = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_peer : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_peer : Void*
        addr = @@mb_has_peer
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "has_peer", 3067735520_i64)
        @@mb_has_peer = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_peer : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_peer : Void*
        addr = @@mb_get_peer
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "get_peer", 3554694381_i64)
        @@mb_get_peer = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_peers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_peers : Void*
        addr = @@mb_get_peers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCMultiplayerPeer", "get_peers", 2382534195_i64)
        @@mb_get_peers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WebRTCMultiplayerPeer < Godot::MultiplayerPeer
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def create_server(channels_config : Godot::GodotArray | ::Array = Godot::GodotArray(Godot::Variant).new) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_create_server
      arr_0 = Bridge.make_godot_array(channels_config)
      arg_0 = arr_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_godot_container(28, arr_0)
      end
    end
    def create_client(peer_id : Int64, channels_config : Godot::GodotArray | ::Array = Godot::GodotArray(Godot::Variant).new) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_create_client
      val_0 = peer_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      arr_1 = Bridge.make_godot_array(channels_config)
      arg_1 = arr_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_godot_container(28, arr_1)
      end
    end
    def create_mesh(peer_id : Int64, channels_config : Godot::GodotArray | ::Array = Godot::GodotArray(Godot::Variant).new) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_create_mesh
      val_0 = peer_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      arr_1 = Bridge.make_godot_array(channels_config)
      arg_1 = arr_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_godot_container(28, arr_1)
      end
    end
    def add_peer(peer : WebRTCPeerConnection?, peer_id : Int64, unreliable_lifetime : Int64 = 1_i64) : Godot::Error
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_add_peer
      arg_ptr_0 = peer ? peer.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      val_1 = peer_id.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = unreliable_lifetime.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
    end
    def remove_peer(peer_id : Int64) : Void
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_remove_peer
      val_0 = peer_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def has_peer(peer_id : Int64) : Bool
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_has_peer
      val_0 = peer_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `has_peer`
    def has_peer?(peer_id : Int64) : Bool
      has_peer(peer_id)
    end
    def get_peer(peer_id : Int64) : Godot::Dictionary
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_get_peer
      val_0 = peer_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_dictionary(ret_buf.to_unsafe.as(Void*), destroy: true)
    end
    def get_peers() : Godot::Dictionary
      mb = ::Godot::MethodBinds::WebRTCMultiplayerPeer.mb_get_peers
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_dictionary(ret_buf.to_unsafe.as(Void*), destroy: true)
    end
  end
  module MethodBinds
    module WebRTCPeerConnection
      @@mb_set_default_extension : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_default_extension : Void*
        addr = @@mb_set_default_extension
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "set_default_extension", 3304788590_i64)
        @@mb_set_default_extension = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_initialize : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_initialize : Void*
        addr = @@mb_initialize
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "initialize", 2625064318_i64)
        @@mb_initialize = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_create_data_channel : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_data_channel : Void*
        addr = @@mb_create_data_channel
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "create_data_channel", 1288557393_i64)
        @@mb_create_data_channel = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_create_offer : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_offer : Void*
        addr = @@mb_create_offer
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "create_offer", 166280745_i64)
        @@mb_create_offer = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_local_description : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_local_description : Void*
        addr = @@mb_set_local_description
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "set_local_description", 852856452_i64)
        @@mb_set_local_description = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_remote_description : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_remote_description : Void*
        addr = @@mb_set_remote_description
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "set_remote_description", 852856452_i64)
        @@mb_set_remote_description = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_ice_candidate : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_ice_candidate : Void*
        addr = @@mb_add_ice_candidate
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "add_ice_candidate", 3958950400_i64)
        @@mb_add_ice_candidate = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_poll : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_poll : Void*
        addr = @@mb_poll
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "poll", 166280745_i64)
        @@mb_poll = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_close : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_close : Void*
        addr = @@mb_close
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "close", 3218959716_i64)
        @@mb_close = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_connection_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_connection_state : Void*
        addr = @@mb_get_connection_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "get_connection_state", 2275710506_i64)
        @@mb_get_connection_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_gathering_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_gathering_state : Void*
        addr = @@mb_get_gathering_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "get_gathering_state", 4262591401_i64)
        @@mb_get_gathering_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_signaling_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_signaling_state : Void*
        addr = @@mb_get_signaling_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebRTCPeerConnection", "get_signaling_state", 3342956226_i64)
        @@mb_get_signaling_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WebRTCPeerConnection < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum ConnectionState : Int64
      StateNew = 0_i64
      StateConnecting = 1_i64
      StateConnected = 2_i64
      StateDisconnected = 3_i64
      StateFailed = 4_i64
      StateClosed = 5_i64
    end
    enum GatheringState : Int64
      GatheringStateNew = 0_i64
      GatheringStateGathering = 1_i64
      GatheringStateComplete = 2_i64
    end
    enum SignalingState : Int64
      SignalingStateStable = 0_i64
      SignalingStateHaveLocalOffer = 1_i64
      SignalingStateHaveRemoteOffer = 2_i64
      SignalingStateHaveLocalPranswer = 3_i64
      SignalingStateHaveRemotePranswer = 4_i64
      SignalingStateClosed = 5_i64
    end
    def self.set_default_extension(extension_class : String) : Void
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_set_default_extension
      sn_0 = Bridge.make_string_name(extension_class)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, Pointer(Void).null, args.to_unsafe.as(Void**))
    ensure
      Bridge.free_string_name(sn_0)
    end
    # Instance convenience delegator for static method `set_default_extension`
    def set_default_extension(extension_class : String) : Void
      self.class.set_default_extension(extension_class)
    end
    def godot_initialize(configuration : Godot::Dictionary | ::Hash = Godot::Dictionary.new) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_initialize
      dict_0 = Bridge.make_godot_dictionary(configuration)
      arg_0 = dict_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_godot_container(27, dict_0)
      end
    end
    def create_data_channel(label : String, options : Godot::Dictionary | ::Hash = Godot::Dictionary.new) : WebRTCDataChannel
      if @destroyed
        _on_dead_engine_access!
        return WebRTCDataChannel._null_return
      elsif @pointer.null?
        return WebRTCDataChannel._null_return
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_create_data_channel
      str_0 = Bridge.make_string(label)
      arg_0 = str_0
      dict_1 = Bridge.make_godot_dictionary(options)
      arg_1 = dict_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), WebRTCDataChannel)
      ensure
        Bridge.free_string(str_0)
        Bridge.free_godot_container(27, dict_1)
      end
    end
    # Nil-safe live accessor for `create_data_channel` (returns `nil` when null or freed)
    def create_data_channel?(label : String, options : Godot::Dictionary | ::Hash = Godot::Dictionary.new) : WebRTCDataChannel?
      create_data_channel(label, options).if_alive
    end
    def create_offer() : Godot::Error
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_create_offer
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::Error)
    end
    def set_local_description(get_type : String, sdp : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_set_local_description
      str_0 = Bridge.make_string(get_type)
      arg_0 = str_0
      str_1 = Bridge.make_string(sdp)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
        Bridge.free_string(str_1)
      end
    end
    def set_remote_description(get_type : String, sdp : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_set_remote_description
      str_0 = Bridge.make_string(get_type)
      arg_0 = str_0
      str_1 = Bridge.make_string(sdp)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
        Bridge.free_string(str_1)
      end
    end
    def add_ice_candidate(media : String, index : Int64, name : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_add_ice_candidate
      str_0 = Bridge.make_string(media)
      arg_0 = str_0
      val_1 = index.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(name)
      arg_2 = str_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
        Bridge.free_string(str_2)
      end
    end
    def poll() : Godot::Error
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_poll
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::Error)
    end
    def close() : Void
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_close
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_connection_state() : ConnectionState
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_get_connection_state
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, ConnectionState)
    end
    def get_gathering_state() : GatheringState
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_get_gathering_state
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, GatheringState)
    end
    def get_signaling_state() : SignalingState
      mb = ::Godot::MethodBinds::WebRTCPeerConnection.mb_get_signaling_state
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, SignalingState)
    end
    godot_signal session_description_created, String, String
    godot_signal ice_candidate_created, String, Int64, String
    godot_signal data_channel_received, WebRTCDataChannel
  end
  class WebRTCPeerConnectionExtension < Godot::WebRTCPeerConnection
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module WebSocketMultiplayerPeer
      @@mb_create_client : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_client : Void*
        addr = @@mb_create_client
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "create_client", 1966198364_i64)
        @@mb_create_client = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_create_server : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_create_server : Void*
        addr = @@mb_create_server
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "create_server", 2400822951_i64)
        @@mb_create_server = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_peer : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_peer : Void*
        addr = @@mb_get_peer
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_peer", 1381378851_i64)
        @@mb_get_peer = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_peer_address : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_peer_address : Void*
        addr = @@mb_get_peer_address
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_peer_address", 844755477_i64)
        @@mb_get_peer_address = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_peer_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_peer_port : Void*
        addr = @@mb_get_peer_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_peer_port", 923996154_i64)
        @@mb_get_peer_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_supported_protocols : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_supported_protocols : Void*
        addr = @@mb_get_supported_protocols
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_supported_protocols", 1139954409_i64)
        @@mb_get_supported_protocols = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_supported_protocols : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_supported_protocols : Void*
        addr = @@mb_set_supported_protocols
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "set_supported_protocols", 4015028928_i64)
        @@mb_set_supported_protocols = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_handshake_headers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_handshake_headers : Void*
        addr = @@mb_get_handshake_headers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_handshake_headers", 1139954409_i64)
        @@mb_get_handshake_headers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_handshake_headers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_handshake_headers : Void*
        addr = @@mb_set_handshake_headers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "set_handshake_headers", 4015028928_i64)
        @@mb_set_handshake_headers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_inbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_inbound_buffer_size : Void*
        addr = @@mb_get_inbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_inbound_buffer_size", 3905245786_i64)
        @@mb_get_inbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_inbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_inbound_buffer_size : Void*
        addr = @@mb_set_inbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "set_inbound_buffer_size", 1286410249_i64)
        @@mb_set_inbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_outbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_outbound_buffer_size : Void*
        addr = @@mb_get_outbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_outbound_buffer_size", 3905245786_i64)
        @@mb_get_outbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_outbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_outbound_buffer_size : Void*
        addr = @@mb_set_outbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "set_outbound_buffer_size", 1286410249_i64)
        @@mb_set_outbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_handshake_timeout : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_handshake_timeout : Void*
        addr = @@mb_get_handshake_timeout
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_handshake_timeout", 1740695150_i64)
        @@mb_get_handshake_timeout = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_handshake_timeout : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_handshake_timeout : Void*
        addr = @@mb_set_handshake_timeout
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "set_handshake_timeout", 373806689_i64)
        @@mb_set_handshake_timeout = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_max_queued_packets : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_max_queued_packets : Void*
        addr = @@mb_set_max_queued_packets
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "set_max_queued_packets", 1286410249_i64)
        @@mb_set_max_queued_packets = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_max_queued_packets : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_max_queued_packets : Void*
        addr = @@mb_get_max_queued_packets
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketMultiplayerPeer", "get_max_queued_packets", 3905245786_i64)
        @@mb_get_max_queued_packets = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WebSocketMultiplayerPeer < Godot::MultiplayerPeer
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def create_client(url : String, tls_client_options : TLSOptions? = nil) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_create_client
      str_0 = Bridge.make_string(url)
      arg_0 = str_0
      arg_ptr_1 = tls_client_options ? tls_client_options.live_pointer : Pointer(Void).null
      arg_1 = pointerof(arg_ptr_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def create_server(port : Int64, bind_address : String = "*", tls_server_options : TLSOptions? = nil) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_create_server
      val_0 = port.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(bind_address)
      arg_1 = str_1
      arg_ptr_2 = tls_server_options ? tls_server_options.live_pointer : Pointer(Void).null
      arg_2 = pointerof(arg_ptr_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_1)
      end
    end
    def get_peer(peer_id : Int64) : WebSocketPeer
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_peer
      val_0 = peer_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), WebSocketPeer)
    end
    # Nil-safe live accessor for `get_peer` (returns `nil` when null or freed)
    def get_peer?(peer_id : Int64) : WebSocketPeer?
      get_peer(peer_id).if_alive
    end
    def get_peer_address(id : Int64) : String
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_call_str("get_peer_address", id)
    end
    def get_peer_port(id : Int64) : Int64
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_peer_port
      val_0 = id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_supported_protocols() : Godot::PackedStringArray
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_supported_protocols
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(34, ret_buf.to_unsafe.as(Void*), Godot::PackedStringArray, destroy: true)
    end
    def set_supported_protocols(protocols : Godot::PackedStringArray | ::Array(String)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_set_supported_protocols
      pba_0 = Bridge.make_packed_array(34, protocols)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(34, pba_0)
      end
    end
    def get_handshake_headers() : Godot::PackedStringArray
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_handshake_headers
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(34, ret_buf.to_unsafe.as(Void*), Godot::PackedStringArray, destroy: true)
    end
    def set_handshake_headers(protocols : Godot::PackedStringArray | ::Array(String)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_set_handshake_headers
      pba_0 = Bridge.make_packed_array(34, protocols)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(34, pba_0)
      end
    end
    def get_inbound_buffer_size() : Int64
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_inbound_buffer_size
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_inbound_buffer_size(buffer_size : Int64) : Void
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_set_inbound_buffer_size
      val_0 = buffer_size.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_outbound_buffer_size() : Int64
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_outbound_buffer_size
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_outbound_buffer_size(buffer_size : Int64) : Void
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_set_outbound_buffer_size
      val_0 = buffer_size.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_handshake_timeout() : Float64
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_handshake_timeout
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_handshake_timeout(timeout : Float64) : Void
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_set_handshake_timeout
      val_0 = timeout.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_max_queued_packets(max_queued_packets : Int64) : Void
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_set_max_queued_packets
      val_0 = max_queued_packets.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_max_queued_packets() : Int64
      mb = ::Godot::MethodBinds::WebSocketMultiplayerPeer.mb_get_max_queued_packets
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `supported_protocols` getter
    def supported_protocols
      get_supported_protocols
    end
    # Property `supported_protocols` setter
    def supported_protocols=(val)
      set_supported_protocols(val)
    end
    # Property `handshake_headers` getter
    def handshake_headers
      get_handshake_headers
    end
    # Property `handshake_headers` setter
    def handshake_headers=(val)
      set_handshake_headers(val)
    end
    # Property `inbound_buffer_size` getter
    def inbound_buffer_size
      get_inbound_buffer_size
    end
    # Property `inbound_buffer_size` setter
    def inbound_buffer_size=(val : Int | Enum)
      set_inbound_buffer_size(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `outbound_buffer_size` getter
    def outbound_buffer_size
      get_outbound_buffer_size
    end
    # Property `outbound_buffer_size` setter
    def outbound_buffer_size=(val : Int | Enum)
      set_outbound_buffer_size(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `handshake_timeout` getter
    def handshake_timeout
      get_handshake_timeout
    end
    # Property `handshake_timeout` setter
    def handshake_timeout=(val : Number)
      set_handshake_timeout(val.to_f64)
    end
    # Property `max_queued_packets` getter
    def max_queued_packets
      get_max_queued_packets
    end
    # Property `max_queued_packets` setter
    def max_queued_packets=(val : Int | Enum)
      set_max_queued_packets(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module WebSocketPeer
      @@mb_connect_to_url : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_connect_to_url : Void*
        addr = @@mb_connect_to_url
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "connect_to_url", 1966198364_i64)
        @@mb_connect_to_url = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_accept_stream : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_accept_stream : Void*
        addr = @@mb_accept_stream
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "accept_stream", 255125695_i64)
        @@mb_accept_stream = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_send : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_send : Void*
        addr = @@mb_send
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "send", 2780360567_i64)
        @@mb_send = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_send_text : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_send_text : Void*
        addr = @@mb_send_text
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "send_text", 166001499_i64)
        @@mb_send_text = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_was_string_packet : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_was_string_packet : Void*
        addr = @@mb_was_string_packet
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "was_string_packet", 36873697_i64)
        @@mb_was_string_packet = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_poll : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_poll : Void*
        addr = @@mb_poll
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "poll", 3218959716_i64)
        @@mb_poll = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_close : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_close : Void*
        addr = @@mb_close
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "close", 1047156615_i64)
        @@mb_close = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_connected_host : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_connected_host : Void*
        addr = @@mb_get_connected_host
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_connected_host", 201670096_i64)
        @@mb_get_connected_host = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_connected_port : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_connected_port : Void*
        addr = @@mb_get_connected_port
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_connected_port", 3905245786_i64)
        @@mb_get_connected_port = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_selected_protocol : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_selected_protocol : Void*
        addr = @@mb_get_selected_protocol
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_selected_protocol", 201670096_i64)
        @@mb_get_selected_protocol = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_requested_url : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_requested_url : Void*
        addr = @@mb_get_requested_url
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_requested_url", 201670096_i64)
        @@mb_get_requested_url = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_no_delay : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_no_delay : Void*
        addr = @@mb_set_no_delay
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "set_no_delay", 2586408642_i64)
        @@mb_set_no_delay = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_current_outbound_buffered_amount : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_current_outbound_buffered_amount : Void*
        addr = @@mb_get_current_outbound_buffered_amount
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_current_outbound_buffered_amount", 3905245786_i64)
        @@mb_get_current_outbound_buffered_amount = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_ready_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_ready_state : Void*
        addr = @@mb_get_ready_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_ready_state", 346482985_i64)
        @@mb_get_ready_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_close_code : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_close_code : Void*
        addr = @@mb_get_close_code
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_close_code", 3905245786_i64)
        @@mb_get_close_code = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_close_reason : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_close_reason : Void*
        addr = @@mb_get_close_reason
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_close_reason", 201670096_i64)
        @@mb_get_close_reason = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_supported_protocols : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_supported_protocols : Void*
        addr = @@mb_get_supported_protocols
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_supported_protocols", 1139954409_i64)
        @@mb_get_supported_protocols = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_supported_protocols : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_supported_protocols : Void*
        addr = @@mb_set_supported_protocols
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "set_supported_protocols", 4015028928_i64)
        @@mb_set_supported_protocols = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_handshake_headers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_handshake_headers : Void*
        addr = @@mb_get_handshake_headers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_handshake_headers", 1139954409_i64)
        @@mb_get_handshake_headers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_handshake_headers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_handshake_headers : Void*
        addr = @@mb_set_handshake_headers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "set_handshake_headers", 4015028928_i64)
        @@mb_set_handshake_headers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_inbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_inbound_buffer_size : Void*
        addr = @@mb_get_inbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_inbound_buffer_size", 3905245786_i64)
        @@mb_get_inbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_inbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_inbound_buffer_size : Void*
        addr = @@mb_set_inbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "set_inbound_buffer_size", 1286410249_i64)
        @@mb_set_inbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_outbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_outbound_buffer_size : Void*
        addr = @@mb_get_outbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_outbound_buffer_size", 3905245786_i64)
        @@mb_get_outbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_outbound_buffer_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_outbound_buffer_size : Void*
        addr = @@mb_set_outbound_buffer_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "set_outbound_buffer_size", 1286410249_i64)
        @@mb_set_outbound_buffer_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_max_queued_packets : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_max_queued_packets : Void*
        addr = @@mb_set_max_queued_packets
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "set_max_queued_packets", 1286410249_i64)
        @@mb_set_max_queued_packets = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_max_queued_packets : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_max_queued_packets : Void*
        addr = @@mb_get_max_queued_packets
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_max_queued_packets", 3905245786_i64)
        @@mb_get_max_queued_packets = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_heartbeat_interval : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_heartbeat_interval : Void*
        addr = @@mb_set_heartbeat_interval
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "set_heartbeat_interval", 373806689_i64)
        @@mb_set_heartbeat_interval = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_heartbeat_interval : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_heartbeat_interval : Void*
        addr = @@mb_get_heartbeat_interval
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebSocketPeer", "get_heartbeat_interval", 1740695150_i64)
        @@mb_get_heartbeat_interval = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WebSocketPeer < Godot::PacketPeer
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum WriteMode : Int64
      WriteModeText = 0_i64
      WriteModeBinary = 1_i64
    end
    enum State : Int64
      StateConnecting = 0_i64
      StateOpen = 1_i64
      StateClosing = 2_i64
      StateClosed = 3_i64
    end
    def connect_to_url(url : String, tls_client_options : TLSOptions? = nil) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_connect_to_url
      str_0 = Bridge.make_string(url)
      arg_0 = str_0
      arg_ptr_1 = tls_client_options ? tls_client_options.live_pointer : Pointer(Void).null
      arg_1 = pointerof(arg_ptr_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def accept_stream(stream : StreamPeer?) : Godot::Error
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_accept_stream
      arg_ptr_0 = stream ? stream.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
    end
    def send(message : Godot::PackedByteArray | Bytes | ::Array(UInt8), write_mode : WriteMode | Int = 1) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_send
      pba_0 = Bridge.make_packed_array(29, message)
      arg_0 = pba_0
      val_1 = write_mode.is_a?(Int) ? write_mode.to_i64 : write_mode.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_godot_container(29, pba_0)
      end
    end
    def send_text(message : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_send_text
      str_0 = Bridge.make_string(message)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def was_string_packet() : Bool
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_was_string_packet
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `was_string_packet`
    def was_string_packet?() : Bool
      was_string_packet()
    end
    def poll() : Void
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_poll
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def close(code : Int64 = 1000_i64, reason : String = "") : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_close
      val_0 = code.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      str_1 = Bridge.make_string(reason)
      arg_1 = str_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_1)
      end
    end
    def get_connected_host() : String
      godot_call_str("get_connected_host")
    end
    def get_connected_port() : Int64
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_connected_port
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_selected_protocol() : String
      godot_call_str("get_selected_protocol")
    end
    def get_requested_url() : String
      godot_call_str("get_requested_url")
    end
    def set_no_delay(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_set_no_delay
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_current_outbound_buffered_amount() : Int64
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_current_outbound_buffered_amount
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_ready_state() : State
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_ready_state
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, State)
    end
    def get_close_code() : Int64
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_close_code
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_close_reason() : String
      godot_call_str("get_close_reason")
    end
    def get_supported_protocols() : Godot::PackedStringArray
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_supported_protocols
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(34, ret_buf.to_unsafe.as(Void*), Godot::PackedStringArray, destroy: true)
    end
    def set_supported_protocols(protocols : Godot::PackedStringArray | ::Array(String)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_set_supported_protocols
      pba_0 = Bridge.make_packed_array(34, protocols)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(34, pba_0)
      end
    end
    def get_handshake_headers() : Godot::PackedStringArray
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_handshake_headers
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(34, ret_buf.to_unsafe.as(Void*), Godot::PackedStringArray, destroy: true)
    end
    def set_handshake_headers(protocols : Godot::PackedStringArray | ::Array(String)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_set_handshake_headers
      pba_0 = Bridge.make_packed_array(34, protocols)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(34, pba_0)
      end
    end
    def get_inbound_buffer_size() : Int64
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_inbound_buffer_size
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_inbound_buffer_size(buffer_size : Int64) : Void
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_set_inbound_buffer_size
      val_0 = buffer_size.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_outbound_buffer_size() : Int64
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_outbound_buffer_size
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_outbound_buffer_size(buffer_size : Int64) : Void
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_set_outbound_buffer_size
      val_0 = buffer_size.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_max_queued_packets(buffer_size : Int64) : Void
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_set_max_queued_packets
      val_0 = buffer_size.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_max_queued_packets() : Int64
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_max_queued_packets
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_heartbeat_interval(interval : Float64) : Void
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_set_heartbeat_interval
      val_0 = interval.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_heartbeat_interval() : Float64
      mb = ::Godot::MethodBinds::WebSocketPeer.mb_get_heartbeat_interval
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `supported_protocols` getter
    def supported_protocols
      get_supported_protocols
    end
    # Property `supported_protocols` setter
    def supported_protocols=(val)
      set_supported_protocols(val)
    end
    # Property `handshake_headers` getter
    def handshake_headers
      get_handshake_headers
    end
    # Property `handshake_headers` setter
    def handshake_headers=(val)
      set_handshake_headers(val)
    end
    # Property `inbound_buffer_size` getter
    def inbound_buffer_size
      get_inbound_buffer_size
    end
    # Property `inbound_buffer_size` setter
    def inbound_buffer_size=(val : Int | Enum)
      set_inbound_buffer_size(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `outbound_buffer_size` getter
    def outbound_buffer_size
      get_outbound_buffer_size
    end
    # Property `outbound_buffer_size` setter
    def outbound_buffer_size=(val : Int | Enum)
      set_outbound_buffer_size(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `max_queued_packets` getter
    def max_queued_packets
      get_max_queued_packets
    end
    # Property `max_queued_packets` setter
    def max_queued_packets=(val : Int | Enum)
      set_max_queued_packets(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `heartbeat_interval` getter
    def heartbeat_interval
      get_heartbeat_interval
    end
    # Property `heartbeat_interval` setter
    def heartbeat_interval=(val : Int | Enum)
      set_heartbeat_interval(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module WebXRInterface
      @@mb_is_session_supported : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_session_supported : Void*
        addr = @@mb_is_session_supported
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "is_session_supported", 83702148_i64)
        @@mb_is_session_supported = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_session_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_session_mode : Void*
        addr = @@mb_set_session_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "set_session_mode", 83702148_i64)
        @@mb_set_session_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_session_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_session_mode : Void*
        addr = @@mb_get_session_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_session_mode", 201670096_i64)
        @@mb_get_session_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_required_features : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_required_features : Void*
        addr = @@mb_set_required_features
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "set_required_features", 83702148_i64)
        @@mb_set_required_features = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_required_features : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_required_features : Void*
        addr = @@mb_get_required_features
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_required_features", 201670096_i64)
        @@mb_get_required_features = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_optional_features : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_optional_features : Void*
        addr = @@mb_set_optional_features
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "set_optional_features", 83702148_i64)
        @@mb_set_optional_features = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_optional_features : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_optional_features : Void*
        addr = @@mb_get_optional_features
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_optional_features", 201670096_i64)
        @@mb_get_optional_features = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_reference_space_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_reference_space_type : Void*
        addr = @@mb_get_reference_space_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_reference_space_type", 201670096_i64)
        @@mb_get_reference_space_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_enabled_features : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_enabled_features : Void*
        addr = @@mb_get_enabled_features
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_enabled_features", 201670096_i64)
        @@mb_get_enabled_features = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_requested_reference_space_types : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_requested_reference_space_types : Void*
        addr = @@mb_set_requested_reference_space_types
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "set_requested_reference_space_types", 83702148_i64)
        @@mb_set_requested_reference_space_types = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_requested_reference_space_types : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_requested_reference_space_types : Void*
        addr = @@mb_get_requested_reference_space_types
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_requested_reference_space_types", 201670096_i64)
        @@mb_get_requested_reference_space_types = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_disable_webxr_layers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_disable_webxr_layers : Void*
        addr = @@mb_set_disable_webxr_layers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "set_disable_webxr_layers", 2586408642_i64)
        @@mb_set_disable_webxr_layers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_disable_webxr_layers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_disable_webxr_layers : Void*
        addr = @@mb_get_disable_webxr_layers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_disable_webxr_layers", 36873697_i64)
        @@mb_get_disable_webxr_layers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_input_source_active : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_input_source_active : Void*
        addr = @@mb_is_input_source_active
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "is_input_source_active", 1116898809_i64)
        @@mb_is_input_source_active = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_source_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_source_tracker : Void*
        addr = @@mb_get_input_source_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_input_source_tracker", 399776966_i64)
        @@mb_get_input_source_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input_source_target_ray_mode : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input_source_target_ray_mode : Void*
        addr = @@mb_get_input_source_target_ray_mode
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_input_source_target_ray_mode", 2852387453_i64)
        @@mb_get_input_source_target_ray_mode = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_visibility_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_visibility_state : Void*
        addr = @@mb_get_visibility_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_visibility_state", 201670096_i64)
        @@mb_get_visibility_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_display_refresh_rate : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_display_refresh_rate : Void*
        addr = @@mb_get_display_refresh_rate
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_display_refresh_rate", 1740695150_i64)
        @@mb_get_display_refresh_rate = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_display_refresh_rate : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_display_refresh_rate : Void*
        addr = @@mb_set_display_refresh_rate
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "set_display_refresh_rate", 373806689_i64)
        @@mb_set_display_refresh_rate = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_available_display_refresh_rates : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_available_display_refresh_rates : Void*
        addr = @@mb_get_available_display_refresh_rates
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WebXRInterface", "get_available_display_refresh_rates", 3995934104_i64)
        @@mb_get_available_display_refresh_rates = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WebXRInterface < Godot::XRInterface
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum TargetRayMode : Int64
      TargetRayModeUnknown = 0_i64
      TargetRayModeGaze = 1_i64
      TargetRayModeTrackedPointer = 2_i64
      TargetRayModeScreen = 3_i64
    end
    def is_session_supported(session_mode : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebXRInterface.mb_is_session_supported
      str_0 = Bridge.make_string(session_mode)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def set_session_mode(session_mode : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebXRInterface.mb_set_session_mode
      str_0 = Bridge.make_string(session_mode)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_session_mode() : String
      godot_call_str("get_session_mode")
    end
    def set_required_features(required_features : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebXRInterface.mb_set_required_features
      str_0 = Bridge.make_string(required_features)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_required_features() : String
      godot_call_str("get_required_features")
    end
    def set_optional_features(optional_features : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebXRInterface.mb_set_optional_features
      str_0 = Bridge.make_string(optional_features)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_optional_features() : String
      godot_call_str("get_optional_features")
    end
    def get_reference_space_type() : String
      godot_call_str("get_reference_space_type")
    end
    def get_enabled_features() : String
      godot_call_str("get_enabled_features")
    end
    def set_requested_reference_space_types(requested_reference_space_types : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::WebXRInterface.mb_set_requested_reference_space_types
      str_0 = Bridge.make_string(requested_reference_space_types)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    def get_requested_reference_space_types() : String
      godot_call_str("get_requested_reference_space_types")
    end
    def set_disable_webxr_layers(disable : Bool) : Void
      mb = ::Godot::MethodBinds::WebXRInterface.mb_set_disable_webxr_layers
      val_0 = disable
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_disable_webxr_layers() : Bool
      mb = ::Godot::MethodBinds::WebXRInterface.mb_get_disable_webxr_layers
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_disable_webxr_layers`
    def get_disable_webxr_layers?() : Bool
      get_disable_webxr_layers()
    end
    def is_input_source_active(input_source_id : Int64) : Bool
      mb = ::Godot::MethodBinds::WebXRInterface.mb_is_input_source_active
      val_0 = input_source_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Predicate alias for `is_input_source_active`
    def is_input_source_active?(input_source_id : Int64) : Bool
      is_input_source_active(input_source_id)
    end
    # Predicate alias for `is_input_source_active`
    def input_source_active?(input_source_id : Int64) : Bool
      is_input_source_active(input_source_id)
    end
    def get_input_source_tracker(input_source_id : Int64) : XRControllerTracker
      mb = ::Godot::MethodBinds::WebXRInterface.mb_get_input_source_tracker
      val_0 = input_source_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), XRControllerTracker)
    end
    # Nil-safe live accessor for `get_input_source_tracker` (returns `nil` when null or freed)
    def get_input_source_tracker?(input_source_id : Int64) : XRControllerTracker?
      get_input_source_tracker(input_source_id).if_alive
    end
    def get_input_source_target_ray_mode(input_source_id : Int64) : TargetRayMode
      mb = ::Godot::MethodBinds::WebXRInterface.mb_get_input_source_target_ray_mode
      val_0 = input_source_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), TargetRayMode)
    end
    def get_visibility_state() : String
      godot_call_str("get_visibility_state")
    end
    def get_display_refresh_rate() : Float64
      mb = ::Godot::MethodBinds::WebXRInterface.mb_get_display_refresh_rate
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_display_refresh_rate(refresh_rate : Float64) : Void
      mb = ::Godot::MethodBinds::WebXRInterface.mb_set_display_refresh_rate
      val_0 = refresh_rate.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_available_display_refresh_rates() : Godot::GodotArray(Godot::Variant)
      mb = ::Godot::MethodBinds::WebXRInterface.mb_get_available_display_refresh_rates
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Variant, destroy: true)
    end
    # Property `session_mode` getter
    def session_mode
      get_session_mode
    end
    # Property `session_mode` setter
    def session_mode=(val)
      set_session_mode(val)
    end
    # Property `required_features` getter
    def required_features
      get_required_features
    end
    # Property `required_features` setter
    def required_features=(val)
      set_required_features(val)
    end
    # Property `optional_features` getter
    def optional_features
      get_optional_features
    end
    # Property `optional_features` setter
    def optional_features=(val)
      set_optional_features(val)
    end
    # Property `requested_reference_space_types` getter
    def requested_reference_space_types
      get_requested_reference_space_types
    end
    # Property `requested_reference_space_types` setter
    def requested_reference_space_types=(val)
      set_requested_reference_space_types(val)
    end
    # Property `disable_webxr_layers` getter
    def disable_webxr_layers
      get_disable_webxr_layers
    end
    def disable_webxr_layers?
      disable_webxr_layers
    end
    # Property `disable_webxr_layers` setter
    def disable_webxr_layers=(val)
      set_disable_webxr_layers(val)
    end
    # Property `reference_space_type` getter
    def reference_space_type
      get_reference_space_type
    end
    # Property `enabled_features` getter
    def enabled_features
      get_enabled_features
    end
    # Property `visibility_state` getter
    def visibility_state
      get_visibility_state
    end
    godot_signal session_supported, String, Bool
    godot_signal session_started
    godot_signal session_ended
    godot_signal session_failed, String
    godot_signal selectstart, Int64
    godot_signal selectend, Int64
    godot_signal squeezestart, Int64
    godot_signal squeeze, Int64
    godot_signal squeezeend, Int64
    godot_signal visibility_state_changed
    godot_signal reference_space_reset
    godot_signal display_refresh_rate_changed
  end
  module MethodBinds
    module WorkerThreadPool
      @@mb_add_task : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_task : Void*
        addr = @@mb_add_task
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "add_task", 3745067146_i64)
        @@mb_add_task = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_task_completed : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_task_completed : Void*
        addr = @@mb_is_task_completed
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "is_task_completed", 1116898809_i64)
        @@mb_is_task_completed = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_wait_for_task_completion : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_wait_for_task_completion : Void*
        addr = @@mb_wait_for_task_completion
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "wait_for_task_completion", 844576869_i64)
        @@mb_wait_for_task_completion = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_caller_task_id : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_caller_task_id : Void*
        addr = @@mb_get_caller_task_id
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "get_caller_task_id", 3905245786_i64)
        @@mb_get_caller_task_id = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_group_task : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_group_task : Void*
        addr = @@mb_add_group_task
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "add_group_task", 1801953219_i64)
        @@mb_add_group_task = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_group_task_completed : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_group_task_completed : Void*
        addr = @@mb_is_group_task_completed
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "is_group_task_completed", 1116898809_i64)
        @@mb_is_group_task_completed = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_group_processed_element_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_group_processed_element_count : Void*
        addr = @@mb_get_group_processed_element_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "get_group_processed_element_count", 923996154_i64)
        @@mb_get_group_processed_element_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_wait_for_group_task_completion : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_wait_for_group_task_completion : Void*
        addr = @@mb_wait_for_group_task_completion
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "wait_for_group_task_completion", 1286410249_i64)
        @@mb_wait_for_group_task_completion = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_caller_group_id : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_caller_group_id : Void*
        addr = @@mb_get_caller_group_id
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorkerThreadPool", "get_caller_group_id", 3905245786_i64)
        @@mb_get_caller_group_id = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WorkerThreadPool < Godot::Object
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def add_task(action : Pointer(Void), high_priority : Bool = false, description : String = "") : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_add_task
      val_0 = action
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = high_priority
      arg_1 = pointerof(val_1).as(Void*)
      str_2 = Bridge.make_string(description)
      arg_2 = str_2
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_2)
      end
    end
    # Class-level singleton delegator for `add_task`
    def self.add_task(action : Pointer(Void), high_priority : Bool = false, description : String = "") : Int64
      instance.add_task(action, high_priority, description)
    end
    def is_task_completed(task_id : Int64) : Bool
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_is_task_completed
      val_0 = task_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `is_task_completed`
    def self.is_task_completed(task_id : Int64) : Bool
      instance.is_task_completed(task_id)
    end
    # Predicate alias for `is_task_completed`
    def is_task_completed?(task_id : Int64) : Bool
      is_task_completed(task_id)
    end
    # Class-level singleton predicate delegator for `is_task_completed?`
    def self.is_task_completed?(task_id : Int64) : Bool
      instance.is_task_completed?(task_id)
    end
    # Predicate alias for `is_task_completed`
    def task_completed?(task_id : Int64) : Bool
      is_task_completed(task_id)
    end
    # Class-level singleton predicate delegator for `task_completed?`
    def self.task_completed?(task_id : Int64) : Bool
      instance.task_completed?(task_id)
    end
    def wait_for_task_completion(task_id : Int64) : Godot::Error
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_wait_for_task_completion
      val_0 = task_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
    end
    # Class-level singleton delegator for `wait_for_task_completion`
    def self.wait_for_task_completion(task_id : Int64) : Godot::Error
      instance.wait_for_task_completion(task_id)
    end
    def get_caller_task_id() : Int64
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_get_caller_task_id
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Class-level singleton delegator for `get_caller_task_id`
    def self.get_caller_task_id() : Int64
      instance.get_caller_task_id()
    end
    def add_group_task(action : Pointer(Void), elements : Int64, tasks_needed : Int64 = -1_i64, high_priority : Bool = false, description : String = "") : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_add_group_task
      val_0 = action
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = elements.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = tasks_needed.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = high_priority
      arg_3 = pointerof(val_3).as(Void*)
      str_4 = Bridge.make_string(description)
      arg_4 = str_4
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_4)
      end
    end
    # Class-level singleton delegator for `add_group_task`
    def self.add_group_task(action : Pointer(Void), elements : Int64, tasks_needed : Int64 = -1_i64, high_priority : Bool = false, description : String = "") : Int64
      instance.add_group_task(action, elements, tasks_needed, high_priority, description)
    end
    def is_group_task_completed(group_id : Int64) : Bool
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_is_group_task_completed
      val_0 = group_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `is_group_task_completed`
    def self.is_group_task_completed(group_id : Int64) : Bool
      instance.is_group_task_completed(group_id)
    end
    # Predicate alias for `is_group_task_completed`
    def is_group_task_completed?(group_id : Int64) : Bool
      is_group_task_completed(group_id)
    end
    # Class-level singleton predicate delegator for `is_group_task_completed?`
    def self.is_group_task_completed?(group_id : Int64) : Bool
      instance.is_group_task_completed?(group_id)
    end
    # Predicate alias for `is_group_task_completed`
    def group_task_completed?(group_id : Int64) : Bool
      is_group_task_completed(group_id)
    end
    # Class-level singleton predicate delegator for `group_task_completed?`
    def self.group_task_completed?(group_id : Int64) : Bool
      instance.group_task_completed?(group_id)
    end
    def get_group_processed_element_count(group_id : Int64) : Int64
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_get_group_processed_element_count
      val_0 = group_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `get_group_processed_element_count`
    def self.get_group_processed_element_count(group_id : Int64) : Int64
      instance.get_group_processed_element_count(group_id)
    end
    def wait_for_group_task_completion(group_id : Int64) : Void
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_wait_for_group_task_completion
      val_0 = group_id.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `wait_for_group_task_completion`
    def self.wait_for_group_task_completion(group_id : Int64) : Void
      instance.wait_for_group_task_completion(group_id)
    end
    def get_caller_group_id() : Int64
      mb = ::Godot::MethodBinds::WorkerThreadPool.mb_get_caller_group_id
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Class-level singleton delegator for `get_caller_group_id`
    def self.get_caller_group_id() : Int64
      instance.get_caller_group_id()
    end
  end
  module MethodBinds
    module World2D
      @@mb_get_canvas : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_canvas : Void*
        addr = @@mb_get_canvas
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World2D", "get_canvas", 2944877500_i64)
        @@mb_get_canvas = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_navigation_map : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_navigation_map : Void*
        addr = @@mb_get_navigation_map
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World2D", "get_navigation_map", 2944877500_i64)
        @@mb_get_navigation_map = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_space : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_space : Void*
        addr = @@mb_get_space
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World2D", "get_space", 2944877500_i64)
        @@mb_get_space = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_direct_space_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_direct_space_state : Void*
        addr = @@mb_get_direct_space_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World2D", "get_direct_space_state", 2506717822_i64)
        @@mb_get_direct_space_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class World2D < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_canvas() : Int64
      mb = ::Godot::MethodBinds::World2D.mb_get_canvas
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_navigation_map() : Int64
      mb = ::Godot::MethodBinds::World2D.mb_get_navigation_map
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_space() : Int64
      mb = ::Godot::MethodBinds::World2D.mb_get_space
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_direct_space_state() : PhysicsDirectSpaceState2D
      mb = ::Godot::MethodBinds::World2D.mb_get_direct_space_state
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, PhysicsDirectSpaceState2D)
    end
    # Nil-safe live accessor for `get_direct_space_state` (returns `nil` when null or freed)
    def get_direct_space_state?() : PhysicsDirectSpaceState2D?
      get_direct_space_state().if_alive
    end
    # Nil-safe shorthand accessor for `get_direct_space_state?`
    def direct_space_state? : PhysicsDirectSpaceState2D?
      get_direct_space_state?
    end
    # Property `canvas` getter
    def canvas
      get_canvas
    end
    # Property `navigation_map` getter
    def navigation_map
      get_navigation_map
    end
    # Property `space` getter
    def space
      get_space
    end
    # Property `direct_space_state` getter
    def direct_space_state
      get_direct_space_state
    end
  end
  module MethodBinds
    module World3D
      @@mb_get_space : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_space : Void*
        addr = @@mb_get_space
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "get_space", 2944877500_i64)
        @@mb_get_space = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_navigation_map : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_navigation_map : Void*
        addr = @@mb_get_navigation_map
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "get_navigation_map", 2944877500_i64)
        @@mb_get_navigation_map = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_scenario : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_scenario : Void*
        addr = @@mb_get_scenario
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "get_scenario", 2944877500_i64)
        @@mb_get_scenario = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_environment : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_environment : Void*
        addr = @@mb_set_environment
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "set_environment", 4143518816_i64)
        @@mb_set_environment = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_environment : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_environment : Void*
        addr = @@mb_get_environment
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "get_environment", 3082064660_i64)
        @@mb_get_environment = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_fallback_environment : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_fallback_environment : Void*
        addr = @@mb_set_fallback_environment
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "set_fallback_environment", 4143518816_i64)
        @@mb_set_fallback_environment = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_fallback_environment : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_fallback_environment : Void*
        addr = @@mb_get_fallback_environment
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "get_fallback_environment", 3082064660_i64)
        @@mb_get_fallback_environment = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_camera_attributes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_camera_attributes : Void*
        addr = @@mb_set_camera_attributes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "set_camera_attributes", 2817810567_i64)
        @@mb_set_camera_attributes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_camera_attributes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_camera_attributes : Void*
        addr = @@mb_get_camera_attributes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "get_camera_attributes", 3921283215_i64)
        @@mb_get_camera_attributes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_direct_space_state : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_direct_space_state : Void*
        addr = @@mb_get_direct_space_state
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("World3D", "get_direct_space_state", 2069328350_i64)
        @@mb_get_direct_space_state = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class World3D < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_space() : Int64
      mb = ::Godot::MethodBinds::World3D.mb_get_space
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_navigation_map() : Int64
      mb = ::Godot::MethodBinds::World3D.mb_get_navigation_map
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_scenario() : Int64
      mb = ::Godot::MethodBinds::World3D.mb_get_scenario
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_environment(env : Environment?) : Void
      mb = ::Godot::MethodBinds::World3D.mb_set_environment
      arg_ptr_0 = env ? env.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_environment() : Environment
      mb = ::Godot::MethodBinds::World3D.mb_get_environment
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Environment)
    end
    # Nil-safe live accessor for `get_environment` (returns `nil` when null or freed)
    def get_environment?() : Environment?
      get_environment().if_alive
    end
    # Nil-safe shorthand accessor for `get_environment?`
    def environment? : Environment?
      get_environment?
    end
    def set_fallback_environment(env : Environment?) : Void
      mb = ::Godot::MethodBinds::World3D.mb_set_fallback_environment
      arg_ptr_0 = env ? env.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_fallback_environment() : Environment
      mb = ::Godot::MethodBinds::World3D.mb_get_fallback_environment
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Environment)
    end
    # Nil-safe live accessor for `get_fallback_environment` (returns `nil` when null or freed)
    def get_fallback_environment?() : Environment?
      get_fallback_environment().if_alive
    end
    # Nil-safe shorthand accessor for `get_fallback_environment?`
    def fallback_environment? : Environment?
      get_fallback_environment?
    end
    def set_camera_attributes(attributes : CameraAttributes?) : Void
      mb = ::Godot::MethodBinds::World3D.mb_set_camera_attributes
      arg_ptr_0 = attributes ? attributes.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_camera_attributes() : CameraAttributes
      mb = ::Godot::MethodBinds::World3D.mb_get_camera_attributes
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, CameraAttributes)
    end
    # Nil-safe live accessor for `get_camera_attributes` (returns `nil` when null or freed)
    def get_camera_attributes?() : CameraAttributes?
      get_camera_attributes().if_alive
    end
    # Nil-safe shorthand accessor for `get_camera_attributes?`
    def camera_attributes? : CameraAttributes?
      get_camera_attributes?
    end
    def get_direct_space_state() : PhysicsDirectSpaceState3D
      mb = ::Godot::MethodBinds::World3D.mb_get_direct_space_state
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, PhysicsDirectSpaceState3D)
    end
    # Nil-safe live accessor for `get_direct_space_state` (returns `nil` when null or freed)
    def get_direct_space_state?() : PhysicsDirectSpaceState3D?
      get_direct_space_state().if_alive
    end
    # Nil-safe shorthand accessor for `get_direct_space_state?`
    def direct_space_state? : PhysicsDirectSpaceState3D?
      get_direct_space_state?
    end
    # Property `environment` getter
    def environment
      get_environment
    end
    # Property `environment` setter
    def environment=(val)
      set_environment(val)
    end
    # Property `fallback_environment` getter
    def fallback_environment
      get_fallback_environment
    end
    # Property `fallback_environment` setter
    def fallback_environment=(val)
      set_fallback_environment(val)
    end
    # Property `camera_attributes` getter
    def camera_attributes
      get_camera_attributes
    end
    # Property `camera_attributes` setter
    def camera_attributes=(val)
      set_camera_attributes(val)
    end
    # Property `space` getter
    def space
      get_space
    end
    # Property `navigation_map` getter
    def navigation_map
      get_navigation_map
    end
    # Property `scenario` getter
    def scenario
      get_scenario
    end
    # Property `direct_space_state` getter
    def direct_space_state
      get_direct_space_state
    end
  end
  module MethodBinds
    module WorldBoundaryShape2D
      @@mb_set_normal : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_normal : Void*
        addr = @@mb_set_normal
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldBoundaryShape2D", "set_normal", 743155724_i64)
        @@mb_set_normal = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_normal : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_normal : Void*
        addr = @@mb_get_normal
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldBoundaryShape2D", "get_normal", 3341600327_i64)
        @@mb_get_normal = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_distance : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_distance : Void*
        addr = @@mb_set_distance
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldBoundaryShape2D", "set_distance", 373806689_i64)
        @@mb_set_distance = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_distance : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_distance : Void*
        addr = @@mb_get_distance
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldBoundaryShape2D", "get_distance", 1740695150_i64)
        @@mb_get_distance = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WorldBoundaryShape2D < Godot::Shape2D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_normal(normal : Vector2) : Void
      mb = ::Godot::MethodBinds::WorldBoundaryShape2D.mb_set_normal
      val_0 = normal
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_normal() : Vector2
      mb = ::Godot::MethodBinds::WorldBoundaryShape2D.mb_get_normal
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector2)
    end
    def set_distance(distance : Float64) : Void
      mb = ::Godot::MethodBinds::WorldBoundaryShape2D.mb_set_distance
      val_0 = distance.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_distance() : Float64
      mb = ::Godot::MethodBinds::WorldBoundaryShape2D.mb_get_distance
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Property `normal` getter
    def normal
      get_normal
    end
    # Property `normal` setter
    def normal=(val)
      set_normal(val)
    end
    # Property `distance` getter
    def distance
      get_distance
    end
    # Property `distance` setter
    def distance=(val : Number)
      set_distance(val.to_f64)
    end
  end
  module MethodBinds
    module WorldBoundaryShape3D
      @@mb_set_plane : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_plane : Void*
        addr = @@mb_set_plane
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldBoundaryShape3D", "set_plane", 3505987427_i64)
        @@mb_set_plane = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_plane : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_plane : Void*
        addr = @@mb_get_plane
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldBoundaryShape3D", "get_plane", 2753500971_i64)
        @@mb_get_plane = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WorldBoundaryShape3D < Godot::Shape3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_plane(plane : Plane) : Void
      mb = ::Godot::MethodBinds::WorldBoundaryShape3D.mb_set_plane
      val_0 = plane
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_plane() : Plane
      mb = ::Godot::MethodBinds::WorldBoundaryShape3D.mb_get_plane
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Plane)
    end
    # Property `plane` getter
    def plane
      get_plane
    end
    # Property `plane` setter
    def plane=(val)
      set_plane(val)
    end
  end
  module MethodBinds
    module WorldEnvironment
      @@mb_set_environment : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_environment : Void*
        addr = @@mb_set_environment
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldEnvironment", "set_environment", 4143518816_i64)
        @@mb_set_environment = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_environment : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_environment : Void*
        addr = @@mb_get_environment
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldEnvironment", "get_environment", 3082064660_i64)
        @@mb_get_environment = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_camera_attributes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_camera_attributes : Void*
        addr = @@mb_set_camera_attributes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldEnvironment", "set_camera_attributes", 2817810567_i64)
        @@mb_set_camera_attributes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_camera_attributes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_camera_attributes : Void*
        addr = @@mb_get_camera_attributes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldEnvironment", "get_camera_attributes", 3921283215_i64)
        @@mb_get_camera_attributes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_compositor : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_compositor : Void*
        addr = @@mb_set_compositor
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldEnvironment", "set_compositor", 1586754307_i64)
        @@mb_set_compositor = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_compositor : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_compositor : Void*
        addr = @@mb_get_compositor
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("WorldEnvironment", "get_compositor", 3647707413_i64)
        @@mb_get_compositor = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class WorldEnvironment < Godot::Node
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_environment(env : Environment?) : Void
      mb = ::Godot::MethodBinds::WorldEnvironment.mb_set_environment
      arg_ptr_0 = env ? env.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_environment() : Environment
      mb = ::Godot::MethodBinds::WorldEnvironment.mb_get_environment
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Environment)
    end
    # Nil-safe live accessor for `get_environment` (returns `nil` when null or freed)
    def get_environment?() : Environment?
      get_environment().if_alive
    end
    # Nil-safe shorthand accessor for `get_environment?`
    def environment? : Environment?
      get_environment?
    end
    def set_camera_attributes(camera_attributes : CameraAttributes?) : Void
      mb = ::Godot::MethodBinds::WorldEnvironment.mb_set_camera_attributes
      arg_ptr_0 = camera_attributes ? camera_attributes.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_camera_attributes() : CameraAttributes
      mb = ::Godot::MethodBinds::WorldEnvironment.mb_get_camera_attributes
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, CameraAttributes)
    end
    # Nil-safe live accessor for `get_camera_attributes` (returns `nil` when null or freed)
    def get_camera_attributes?() : CameraAttributes?
      get_camera_attributes().if_alive
    end
    # Nil-safe shorthand accessor for `get_camera_attributes?`
    def camera_attributes? : CameraAttributes?
      get_camera_attributes?
    end
    def set_compositor(compositor : Compositor?) : Void
      mb = ::Godot::MethodBinds::WorldEnvironment.mb_set_compositor
      arg_ptr_0 = compositor ? compositor.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_compositor() : Compositor
      mb = ::Godot::MethodBinds::WorldEnvironment.mb_get_compositor
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, Compositor)
    end
    # Nil-safe live accessor for `get_compositor` (returns `nil` when null or freed)
    def get_compositor?() : Compositor?
      get_compositor().if_alive
    end
    # Nil-safe shorthand accessor for `get_compositor?`
    def compositor? : Compositor?
      get_compositor?
    end
    # Property `environment` getter
    def environment
      get_environment
    end
    # Property `environment` setter
    def environment=(val)
      set_environment(val)
    end
    # Property `camera_attributes` getter
    def camera_attributes
      get_camera_attributes
    end
    # Property `camera_attributes` setter
    def camera_attributes=(val)
      set_camera_attributes(val)
    end
    # Property `compositor` getter
    def compositor
      get_compositor
    end
    # Property `compositor` setter
    def compositor=(val)
      set_compositor(val)
    end
  end
  module MethodBinds
    module X509Certificate
      @@mb_save : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_save : Void*
        addr = @@mb_save
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("X509Certificate", "save", 166001499_i64)
        @@mb_save = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_load : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_load : Void*
        addr = @@mb_load
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("X509Certificate", "load", 166001499_i64)
        @@mb_load = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_save_to_string : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_save_to_string : Void*
        addr = @@mb_save_to_string
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("X509Certificate", "save_to_string", 2841200299_i64)
        @@mb_save_to_string = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_load_from_string : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_load_from_string : Void*
        addr = @@mb_load_from_string
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("X509Certificate", "load_from_string", 166001499_i64)
        @@mb_load_from_string = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class X509Certificate < Godot::Resource
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def save(path : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::X509Certificate.mb_save
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def load(path : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::X509Certificate.mb_load
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def save_to_string() : String
      godot_call_str("save_to_string")
    end
    def load_from_string(string : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::X509Certificate.mb_load_from_string
      str_0 = Bridge.make_string(string)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
  end
  module MethodBinds
    module XMLParser
      @@mb_read : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_read : Void*
        addr = @@mb_read
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "read", 166280745_i64)
        @@mb_read = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_type : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_type : Void*
        addr = @@mb_get_node_type
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_node_type", 2984359541_i64)
        @@mb_get_node_type = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_name : Void*
        addr = @@mb_get_node_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_node_name", 201670096_i64)
        @@mb_get_node_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_data : Void*
        addr = @@mb_get_node_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_node_data", 201670096_i64)
        @@mb_get_node_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_node_offset : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_node_offset : Void*
        addr = @@mb_get_node_offset
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_node_offset", 3905245786_i64)
        @@mb_get_node_offset = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_attribute_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_attribute_count : Void*
        addr = @@mb_get_attribute_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_attribute_count", 3905245786_i64)
        @@mb_get_attribute_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_attribute_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_attribute_name : Void*
        addr = @@mb_get_attribute_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_attribute_name", 844755477_i64)
        @@mb_get_attribute_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_attribute_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_attribute_value : Void*
        addr = @@mb_get_attribute_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_attribute_value", 844755477_i64)
        @@mb_get_attribute_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_has_attribute : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_has_attribute : Void*
        addr = @@mb_has_attribute
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "has_attribute", 3927539163_i64)
        @@mb_has_attribute = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_named_attribute_value : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_named_attribute_value : Void*
        addr = @@mb_get_named_attribute_value
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_named_attribute_value", 3135753539_i64)
        @@mb_get_named_attribute_value = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_named_attribute_value_safe : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_named_attribute_value_safe : Void*
        addr = @@mb_get_named_attribute_value_safe
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_named_attribute_value_safe", 3135753539_i64)
        @@mb_get_named_attribute_value_safe = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_empty : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_empty : Void*
        addr = @@mb_is_empty
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "is_empty", 36873697_i64)
        @@mb_is_empty = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_current_line : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_current_line : Void*
        addr = @@mb_get_current_line
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "get_current_line", 3905245786_i64)
        @@mb_get_current_line = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_skip_section : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_skip_section : Void*
        addr = @@mb_skip_section
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "skip_section", 3218959716_i64)
        @@mb_skip_section = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_seek : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_seek : Void*
        addr = @@mb_seek
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "seek", 844576869_i64)
        @@mb_seek = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_open : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_open : Void*
        addr = @@mb_open
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "open", 166001499_i64)
        @@mb_open = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_open_buffer : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_open_buffer : Void*
        addr = @@mb_open_buffer
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XMLParser", "open_buffer", 680677267_i64)
        @@mb_open_buffer = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XMLParser < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum NodeType : Int64
      NodeNone = 0_i64
      NodeElement = 1_i64
      NodeElementEnd = 2_i64
      NodeText = 3_i64
      NodeComment = 4_i64
      NodeCdata = 5_i64
      NodeUnknown = 6_i64
    end
    def read() : Godot::Error
      mb = ::Godot::MethodBinds::XMLParser.mb_read
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::Error)
    end
    def get_node_type() : NodeType
      mb = ::Godot::MethodBinds::XMLParser.mb_get_node_type
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, NodeType)
    end
    def get_node_name() : String
      godot_call_str("get_node_name")
    end
    def get_node_data() : String
      godot_call_str("get_node_data")
    end
    def get_node_offset() : Int64
      mb = ::Godot::MethodBinds::XMLParser.mb_get_node_offset
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_attribute_count() : Int64
      mb = ::Godot::MethodBinds::XMLParser.mb_get_attribute_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_attribute_name(idx : Int64) : String
      val_0 = idx.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_call_str("get_attribute_name", idx)
    end
    def get_attribute_value(idx : Int64) : String
      val_0 = idx.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_call_str("get_attribute_value", idx)
    end
    def has_attribute(name : String) : Bool
      if @destroyed
        _on_dead_engine_access!
        return false
      elsif @pointer.null?
        return false
      end
      begin
      mb = ::Godot::MethodBinds::XMLParser.mb_has_attribute
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    # Predicate alias for `has_attribute`
    def has_attribute?(name : String) : Bool
      has_attribute(name)
    end
    def get_named_attribute_value(name : String) : String
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_call_str("get_named_attribute_value", name)
    ensure
      Bridge.free_string(str_0)
    end
    def get_named_attribute_value_safe(name : String) : String
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_call_str("get_named_attribute_value_safe", name)
    ensure
      Bridge.free_string(str_0)
    end
    def is_empty() : Bool
      mb = ::Godot::MethodBinds::XMLParser.mb_is_empty
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_empty`
    def is_empty?() : Bool
      is_empty()
    end
    # Predicate alias for `is_empty`
    def empty?() : Bool
      is_empty()
    end
    def get_current_line() : Int64
      mb = ::Godot::MethodBinds::XMLParser.mb_get_current_line
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def skip_section() : Void
      mb = ::Godot::MethodBinds::XMLParser.mb_skip_section
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def seek(position : Int64) : Godot::Error
      mb = ::Godot::MethodBinds::XMLParser.mb_seek
      val_0 = position.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
    end
    def open(file : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::XMLParser.mb_open
      str_0 = Bridge.make_string(file)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def open_buffer(buffer : Godot::PackedByteArray | Bytes | ::Array(UInt8)) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::XMLParser.mb_open_buffer
      pba_0 = Bridge.make_packed_array(29, buffer)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_godot_container(29, pba_0)
      end
    end
  end
  module MethodBinds
    module XRNode3D
      @@mb_set_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_tracker : Void*
        addr = @@mb_set_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "set_tracker", 3304788590_i64)
        @@mb_set_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_tracker : Void*
        addr = @@mb_get_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "get_tracker", 2002593661_i64)
        @@mb_get_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_pose_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_pose_name : Void*
        addr = @@mb_set_pose_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "set_pose_name", 3304788590_i64)
        @@mb_set_pose_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_pose_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_pose_name : Void*
        addr = @@mb_get_pose_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "get_pose_name", 2002593661_i64)
        @@mb_get_pose_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_show_when_tracked : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_show_when_tracked : Void*
        addr = @@mb_set_show_when_tracked
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "set_show_when_tracked", 2586408642_i64)
        @@mb_set_show_when_tracked = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_show_when_tracked : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_show_when_tracked : Void*
        addr = @@mb_get_show_when_tracked
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "get_show_when_tracked", 36873697_i64)
        @@mb_get_show_when_tracked = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_is_active : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_is_active : Void*
        addr = @@mb_get_is_active
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "get_is_active", 36873697_i64)
        @@mb_get_is_active = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_has_tracking_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_has_tracking_data : Void*
        addr = @@mb_get_has_tracking_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "get_has_tracking_data", 36873697_i64)
        @@mb_get_has_tracking_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_pose : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_pose : Void*
        addr = @@mb_get_pose
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "get_pose", 2806551826_i64)
        @@mb_get_pose = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_trigger_haptic_pulse : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_trigger_haptic_pulse : Void*
        addr = @@mb_trigger_haptic_pulse
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRNode3D", "trigger_haptic_pulse", 508576839_i64)
        @@mb_trigger_haptic_pulse = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRNode3D < Godot::Node3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_tracker(tracker_name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRNode3D.mb_set_tracker
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_tracker() : String
      godot_call_str("get_tracker")
    end
    def set_pose_name(pose : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRNode3D.mb_set_pose_name
      sn_0 = Bridge.make_string_name(pose)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_pose_name() : String
      godot_call_str("get_pose_name")
    end
    def set_show_when_tracked(show : Bool) : Void
      mb = ::Godot::MethodBinds::XRNode3D.mb_set_show_when_tracked
      val_0 = show
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_show_when_tracked() : Bool
      mb = ::Godot::MethodBinds::XRNode3D.mb_get_show_when_tracked
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_show_when_tracked`
    def get_show_when_tracked?() : Bool
      get_show_when_tracked()
    end
    def get_is_active() : Bool
      mb = ::Godot::MethodBinds::XRNode3D.mb_get_is_active
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_is_active`
    def get_is_active?() : Bool
      get_is_active()
    end
    def get_has_tracking_data() : Bool
      mb = ::Godot::MethodBinds::XRNode3D.mb_get_has_tracking_data
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_has_tracking_data`
    def get_has_tracking_data?() : Bool
      get_has_tracking_data()
    end
    def get_pose() : XRPose
      mb = ::Godot::MethodBinds::XRNode3D.mb_get_pose
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, XRPose)
    end
    # Nil-safe live accessor for `get_pose` (returns `nil` when null or freed)
    def get_pose?() : XRPose?
      get_pose().if_alive
    end
    # Nil-safe shorthand accessor for `get_pose?`
    def pose? : XRPose?
      get_pose?
    end
    def trigger_haptic_pulse(action_name : String, frequency : Float64, amplitude : Float64, duration_sec : Float64, delay_sec : Float64) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRNode3D.mb_trigger_haptic_pulse
      str_0 = Bridge.make_string(action_name)
      arg_0 = str_0
      val_1 = frequency.to_f64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = amplitude.to_f64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = duration_sec.to_f64
      arg_3 = pointerof(val_3).as(Void*)
      val_4 = delay_sec.to_f64
      arg_4 = pointerof(val_4).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    # Property `tracker` getter
    def tracker
      get_tracker
    end
    # Property `tracker` setter
    def tracker=(val)
      set_tracker(val)
    end
    # Property `pose` getter
    def pose
      get_pose_name
    end
    # Property `pose` setter
    def pose=(val)
      set_pose_name(val)
    end
    # Property `show_when_tracked` getter
    def show_when_tracked
      get_show_when_tracked
    end
    def show_when_tracked?
      show_when_tracked
    end
    # Property `show_when_tracked` setter
    def show_when_tracked=(val)
      set_show_when_tracked(val)
    end
    godot_signal tracking_changed, Bool
  end
  module MethodBinds
    module XRAnchor3D
      @@mb_get_size : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_size : Void*
        addr = @@mb_get_size
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRAnchor3D", "get_size", 3360562783_i64)
        @@mb_get_size = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_plane : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_plane : Void*
        addr = @@mb_get_plane
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRAnchor3D", "get_plane", 2753500971_i64)
        @@mb_get_plane = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRAnchor3D < Godot::XRNode3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_size() : Vector3
      mb = ::Godot::MethodBinds::XRAnchor3D.mb_get_size
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    def get_plane() : Plane
      mb = ::Godot::MethodBinds::XRAnchor3D.mb_get_plane
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Plane)
    end
  end
  module MethodBinds
    module XRBodyModifier3D
      @@mb_set_body_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_body_tracker : Void*
        addr = @@mb_set_body_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyModifier3D", "set_body_tracker", 3304788590_i64)
        @@mb_set_body_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_body_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_body_tracker : Void*
        addr = @@mb_get_body_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyModifier3D", "get_body_tracker", 2002593661_i64)
        @@mb_get_body_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_body_update : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_body_update : Void*
        addr = @@mb_set_body_update
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyModifier3D", "set_body_update", 2211199417_i64)
        @@mb_set_body_update = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_body_update : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_body_update : Void*
        addr = @@mb_get_body_update
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyModifier3D", "get_body_update", 2642335328_i64)
        @@mb_get_body_update = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_bone_update : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_bone_update : Void*
        addr = @@mb_set_bone_update
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyModifier3D", "set_bone_update", 3356796943_i64)
        @@mb_set_bone_update = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_bone_update : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_bone_update : Void*
        addr = @@mb_get_bone_update
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyModifier3D", "get_bone_update", 1309305964_i64)
        @@mb_get_bone_update = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRBodyModifier3D < Godot::SkeletonModifier3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum BodyUpdate : Int64
      BodyUpdateUpperBody = 1_i64
      BodyUpdateLowerBody = 2_i64
      BodyUpdateHands = 4_i64
    end
    enum BoneUpdate : Int64
      BoneUpdateFull = 0_i64
      BoneUpdateRotationOnly = 1_i64
      BoneUpdateMax = 2_i64
    end
    def set_body_tracker(tracker_name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRBodyModifier3D.mb_set_body_tracker
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_body_tracker() : String
      godot_call_str("get_body_tracker")
    end
    def set_body_update(body_update : BodyUpdate | Int) : Void
      mb = ::Godot::MethodBinds::XRBodyModifier3D.mb_set_body_update
      val_0 = body_update.is_a?(Int) ? body_update.to_i64 : body_update.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_body_update() : BodyUpdate
      mb = ::Godot::MethodBinds::XRBodyModifier3D.mb_get_body_update
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, BodyUpdate)
    end
    def set_bone_update(bone_update : BoneUpdate | Int) : Void
      mb = ::Godot::MethodBinds::XRBodyModifier3D.mb_set_bone_update
      val_0 = bone_update.is_a?(Int) ? bone_update.to_i64 : bone_update.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_bone_update() : BoneUpdate
      mb = ::Godot::MethodBinds::XRBodyModifier3D.mb_get_bone_update
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, BoneUpdate)
    end
    # Property `body_tracker` getter
    def body_tracker
      get_body_tracker
    end
    # Property `body_tracker` setter
    def body_tracker=(val)
      set_body_tracker(val)
    end
    # Property `body_update` getter
    def body_update
      get_body_update
    end
    # Property `body_update` setter
    def body_update=(val : Int | Enum)
      set_body_update(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
    # Property `bone_update` getter
    def bone_update
      get_bone_update
    end
    # Property `bone_update` setter
    def bone_update=(val : Int | Enum)
      set_bone_update(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module XRBodyTracker
      @@mb_set_has_tracking_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_has_tracking_data : Void*
        addr = @@mb_set_has_tracking_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "set_has_tracking_data", 2586408642_i64)
        @@mb_set_has_tracking_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_has_tracking_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_has_tracking_data : Void*
        addr = @@mb_get_has_tracking_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "get_has_tracking_data", 36873697_i64)
        @@mb_get_has_tracking_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_body_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_body_flags : Void*
        addr = @@mb_set_body_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "set_body_flags", 2103235750_i64)
        @@mb_set_body_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_body_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_body_flags : Void*
        addr = @@mb_get_body_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "get_body_flags", 3543166366_i64)
        @@mb_get_body_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_joint_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_joint_flags : Void*
        addr = @@mb_set_joint_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "set_joint_flags", 592144999_i64)
        @@mb_set_joint_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_joint_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_joint_flags : Void*
        addr = @@mb_get_joint_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "get_joint_flags", 1030162609_i64)
        @@mb_get_joint_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_joint_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_joint_transform : Void*
        addr = @@mb_set_joint_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "set_joint_transform", 2635424328_i64)
        @@mb_set_joint_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_joint_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_joint_transform : Void*
        addr = @@mb_get_joint_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRBodyTracker", "get_joint_transform", 3474811534_i64)
        @@mb_get_joint_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRBodyTracker < Godot::XRPositionalTracker
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum BodyFlags : Int64
      BodyFlagUpperBodySupported = 1_i64
      BodyFlagLowerBodySupported = 2_i64
      BodyFlagHandsSupported = 4_i64
    end
    enum Joint : Int64
      JointRoot = 0_i64
      JointHips = 1_i64
      JointSpine = 2_i64
      JointChest = 3_i64
      JointUpperChest = 4_i64
      JointNeck = 5_i64
      JointHead = 6_i64
      JointHeadTip = 7_i64
      JointLeftShoulder = 8_i64
      JointLeftUpperArm = 9_i64
      JointLeftLowerArm = 10_i64
      JointRightShoulder = 11_i64
      JointRightUpperArm = 12_i64
      JointRightLowerArm = 13_i64
      JointLeftUpperLeg = 14_i64
      JointLeftLowerLeg = 15_i64
      JointLeftFoot = 16_i64
      JointLeftToes = 17_i64
      JointRightUpperLeg = 18_i64
      JointRightLowerLeg = 19_i64
      JointRightFoot = 20_i64
      JointRightToes = 21_i64
      JointLeftHand = 22_i64
      JointLeftPalm = 23_i64
      JointLeftWrist = 24_i64
      JointLeftThumbMetacarpal = 25_i64
      JointLeftThumbPhalanxProximal = 26_i64
      JointLeftThumbPhalanxDistal = 27_i64
      JointLeftThumbTip = 28_i64
      JointLeftIndexFingerMetacarpal = 29_i64
      JointLeftIndexFingerPhalanxProximal = 30_i64
      JointLeftIndexFingerPhalanxIntermediate = 31_i64
      JointLeftIndexFingerPhalanxDistal = 32_i64
      JointLeftIndexFingerTip = 33_i64
      JointLeftMiddleFingerMetacarpal = 34_i64
      JointLeftMiddleFingerPhalanxProximal = 35_i64
      JointLeftMiddleFingerPhalanxIntermediate = 36_i64
      JointLeftMiddleFingerPhalanxDistal = 37_i64
      JointLeftMiddleFingerTip = 38_i64
      JointLeftRingFingerMetacarpal = 39_i64
      JointLeftRingFingerPhalanxProximal = 40_i64
      JointLeftRingFingerPhalanxIntermediate = 41_i64
      JointLeftRingFingerPhalanxDistal = 42_i64
      JointLeftRingFingerTip = 43_i64
      JointLeftPinkyFingerMetacarpal = 44_i64
      JointLeftPinkyFingerPhalanxProximal = 45_i64
      JointLeftPinkyFingerPhalanxIntermediate = 46_i64
      JointLeftPinkyFingerPhalanxDistal = 47_i64
      JointLeftPinkyFingerTip = 48_i64
      JointRightHand = 49_i64
      JointRightPalm = 50_i64
      JointRightWrist = 51_i64
      JointRightThumbMetacarpal = 52_i64
      JointRightThumbPhalanxProximal = 53_i64
      JointRightThumbPhalanxDistal = 54_i64
      JointRightThumbTip = 55_i64
      JointRightIndexFingerMetacarpal = 56_i64
      JointRightIndexFingerPhalanxProximal = 57_i64
      JointRightIndexFingerPhalanxIntermediate = 58_i64
      JointRightIndexFingerPhalanxDistal = 59_i64
      JointRightIndexFingerTip = 60_i64
      JointRightMiddleFingerMetacarpal = 61_i64
      JointRightMiddleFingerPhalanxProximal = 62_i64
      JointRightMiddleFingerPhalanxIntermediate = 63_i64
      JointRightMiddleFingerPhalanxDistal = 64_i64
      JointRightMiddleFingerTip = 65_i64
      JointRightRingFingerMetacarpal = 66_i64
      JointRightRingFingerPhalanxProximal = 67_i64
      JointRightRingFingerPhalanxIntermediate = 68_i64
      JointRightRingFingerPhalanxDistal = 69_i64
      JointRightRingFingerTip = 70_i64
      JointRightPinkyFingerMetacarpal = 71_i64
      JointRightPinkyFingerPhalanxProximal = 72_i64
      JointRightPinkyFingerPhalanxIntermediate = 73_i64
      JointRightPinkyFingerPhalanxDistal = 74_i64
      JointRightPinkyFingerTip = 75_i64
      JointLowerChest = 76_i64
      JointLeftScapula = 77_i64
      JointLeftWristTwist = 78_i64
      JointRightScapula = 79_i64
      JointRightWristTwist = 80_i64
      JointLeftFootTwist = 81_i64
      JointLeftHeel = 82_i64
      JointLeftMiddleFoot = 83_i64
      JointRightFootTwist = 84_i64
      JointRightHeel = 85_i64
      JointRightMiddleFoot = 86_i64
      JointMax = 87_i64
    end
    enum JointFlags : Int64
      JointFlagOrientationValid = 1_i64
      JointFlagOrientationTracked = 2_i64
      JointFlagPositionValid = 4_i64
      JointFlagPositionTracked = 8_i64
    end
    def set_has_tracking_data(has_data : Bool) : Void
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_set_has_tracking_data
      val_0 = has_data
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_has_tracking_data() : Bool
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_get_has_tracking_data
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_has_tracking_data`
    def get_has_tracking_data?() : Bool
      get_has_tracking_data()
    end
    def set_body_flags(flags : BodyFlags | Int) : Void
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_set_body_flags
      val_0 = flags.is_a?(Int) ? flags.to_i64 : flags.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_body_flags() : BodyFlags
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_get_body_flags
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, BodyFlags)
    end
    def set_joint_flags(joint : Joint | Int, flags : JointFlags | Int) : Void
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_set_joint_flags
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = flags.is_a?(Int) ? flags.to_i64 : flags.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_joint_flags(joint : Joint | Int) : JointFlags
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_get_joint_flags
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), JointFlags)
    end
    def set_joint_transform(joint : Joint | Int, transform : Transform3D) : Void
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_set_joint_transform
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = transform
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_joint_transform(joint : Joint | Int) : Transform3D
      mb = ::Godot::MethodBinds::XRBodyTracker.mb_get_joint_transform
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_val(mb, @pointer, args.to_unsafe.as(Void**), Transform3D)
    end
    # Property `has_tracking_data` getter
    def has_tracking_data
      get_has_tracking_data
    end
    def has_tracking_data?
      has_tracking_data
    end
    # Property `has_tracking_data` setter
    def has_tracking_data=(val)
      set_has_tracking_data(val)
    end
    # Property `body_flags` getter
    def body_flags
      get_body_flags
    end
    # Property `body_flags` setter
    def body_flags=(val : Int | Enum)
      set_body_flags(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module XRCamera3D
      @@mb_set_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_tracker : Void*
        addr = @@mb_set_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRCamera3D", "set_tracker", 3304788590_i64)
        @@mb_set_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_tracker : Void*
        addr = @@mb_get_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRCamera3D", "get_tracker", 2002593661_i64)
        @@mb_get_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRCamera3D < Godot::Camera3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_tracker(tracker_name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRCamera3D.mb_set_tracker
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_tracker() : String
      godot_call_str("get_tracker")
    end
    # Property `tracker` getter
    def tracker
      get_tracker
    end
    # Property `tracker` setter
    def tracker=(val)
      set_tracker(val)
    end
  end
  module MethodBinds
    module XRController3D
      @@mb_is_button_pressed : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_button_pressed : Void*
        addr = @@mb_is_button_pressed
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRController3D", "is_button_pressed", 2619796661_i64)
        @@mb_is_button_pressed = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_input : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_input : Void*
        addr = @@mb_get_input
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRController3D", "get_input", 2760726917_i64)
        @@mb_get_input = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_float : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_float : Void*
        addr = @@mb_get_float
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRController3D", "get_float", 2349060816_i64)
        @@mb_get_float = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_vector2 : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_vector2 : Void*
        addr = @@mb_get_vector2
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRController3D", "get_vector2", 3100822709_i64)
        @@mb_get_vector2 = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_tracker_hand : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_tracker_hand : Void*
        addr = @@mb_get_tracker_hand
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRController3D", "get_tracker_hand", 4181770860_i64)
        @@mb_get_tracker_hand = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRController3D < Godot::XRNode3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def is_button_pressed(name : String) : Bool
      if @destroyed
        _on_dead_engine_access!
        return false
      elsif @pointer.null?
        return false
      end
      begin
      mb = ::Godot::MethodBinds::XRController3D.mb_is_button_pressed
      sn_0 = Bridge.make_string_name(name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    # Predicate alias for `is_button_pressed`
    def is_button_pressed?(name : String) : Bool
      is_button_pressed(name)
    end
    # Predicate alias for `is_button_pressed`
    def button_pressed?(name : String) : Bool
      is_button_pressed(name)
    end
    def get_input(name : String) : Pointer(Void)
      if @destroyed
        _on_dead_engine_access!
        return Pointer(Void).null
      elsif @pointer.null?
        return Pointer(Void).null
      end
      begin
      mb = ::Godot::MethodBinds::XRController3D.mb_get_input
      sn_0 = Bridge.make_string_name(name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      ret_var = StaticArray(UInt8, 24).new(0_u8)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_var.to_unsafe.as(Void*))
      Bridge.unpack_variant_return_ptr(ret_var.to_unsafe.as(Void*))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_float(name : String) : Float64
      if @destroyed
        _on_dead_engine_access!
        return 0.0_f64
      elsif @pointer.null?
        return 0.0_f64
      end
      begin
      mb = ::Godot::MethodBinds::XRController3D.mb_get_float
      sn_0 = Bridge.make_string_name(name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_float(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_vector2(name : String) : Vector2
      if @destroyed
        _on_dead_engine_access!
        return Vector2.new
      elsif @pointer.null?
        return Vector2.new
      end
      begin
      mb = ::Godot::MethodBinds::XRController3D.mb_get_vector2
      sn_0 = Bridge.make_string_name(name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_val(mb, @pointer, args.to_unsafe.as(Void**), Vector2)
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_tracker_hand() : Godot::XRPositionalTracker::TrackerHand
      mb = ::Godot::MethodBinds::XRController3D.mb_get_tracker_hand
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::XRPositionalTracker::TrackerHand)
    end
    godot_signal button_pressed, String
    godot_signal button_released, String
    godot_signal input_float_changed, String, Float64
    godot_signal input_vector2_changed, String, Vector2
    godot_signal profile_changed, String
  end
  class XRControllerTracker < Godot::XRPositionalTracker
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
  end
  module MethodBinds
    module XRFaceModifier3D
      @@mb_set_face_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_face_tracker : Void*
        addr = @@mb_set_face_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceModifier3D", "set_face_tracker", 3304788590_i64)
        @@mb_set_face_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_face_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_face_tracker : Void*
        addr = @@mb_get_face_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceModifier3D", "get_face_tracker", 2002593661_i64)
        @@mb_get_face_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_target : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_target : Void*
        addr = @@mb_set_target
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceModifier3D", "set_target", 1348162250_i64)
        @@mb_set_target = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_target : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_target : Void*
        addr = @@mb_get_target
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceModifier3D", "get_target", 4075236667_i64)
        @@mb_get_target = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRFaceModifier3D < Godot::Node3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_face_tracker(tracker_name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRFaceModifier3D.mb_set_face_tracker
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_face_tracker() : String
      godot_call_str("get_face_tracker")
    end
    def set_target(target : NodePath | String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRFaceModifier3D.mb_set_target
      np_0 = Bridge.make_nodepath(target.to_s)
      arg_0 = np_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_nodepath(np_0)
      end
    end
    def get_target() : NodePath
      NodePath.new(godot_call_str("get_target"))
    end
    # Property `face_tracker` getter
    def face_tracker
      get_face_tracker
    end
    # Property `face_tracker` setter
    def face_tracker=(val)
      set_face_tracker(val)
    end
    # Property `target` getter
    def target
      get_target
    end
    # Property `target` setter
    def target=(val)
      set_target(val)
    end
  end
  module MethodBinds
    module XRFaceTracker
      @@mb_get_blend_shape : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_blend_shape : Void*
        addr = @@mb_get_blend_shape
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceTracker", "get_blend_shape", 330010046_i64)
        @@mb_get_blend_shape = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_blend_shape : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_blend_shape : Void*
        addr = @@mb_set_blend_shape
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceTracker", "set_blend_shape", 2352588791_i64)
        @@mb_set_blend_shape = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_blend_shapes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_blend_shapes : Void*
        addr = @@mb_get_blend_shapes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceTracker", "get_blend_shapes", 675695659_i64)
        @@mb_get_blend_shapes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_blend_shapes : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_blend_shapes : Void*
        addr = @@mb_set_blend_shapes
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRFaceTracker", "set_blend_shapes", 2899603908_i64)
        @@mb_set_blend_shapes = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRFaceTracker < Godot::XRTracker
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum BlendShapeEntry : Int64
      FtEyeLookOutRight = 0_i64
      FtEyeLookInRight = 1_i64
      FtEyeLookUpRight = 2_i64
      FtEyeLookDownRight = 3_i64
      FtEyeLookOutLeft = 4_i64
      FtEyeLookInLeft = 5_i64
      FtEyeLookUpLeft = 6_i64
      FtEyeLookDownLeft = 7_i64
      FtEyeClosedRight = 8_i64
      FtEyeClosedLeft = 9_i64
      FtEyeSquintRight = 10_i64
      FtEyeSquintLeft = 11_i64
      FtEyeWideRight = 12_i64
      FtEyeWideLeft = 13_i64
      FtEyeDilationRight = 14_i64
      FtEyeDilationLeft = 15_i64
      FtEyeConstrictRight = 16_i64
      FtEyeConstrictLeft = 17_i64
      FtBrowPinchRight = 18_i64
      FtBrowPinchLeft = 19_i64
      FtBrowLowererRight = 20_i64
      FtBrowLowererLeft = 21_i64
      FtBrowInnerUpRight = 22_i64
      FtBrowInnerUpLeft = 23_i64
      FtBrowOuterUpRight = 24_i64
      FtBrowOuterUpLeft = 25_i64
      FtNoseSneerRight = 26_i64
      FtNoseSneerLeft = 27_i64
      FtNasalDilationRight = 28_i64
      FtNasalDilationLeft = 29_i64
      FtNasalConstrictRight = 30_i64
      FtNasalConstrictLeft = 31_i64
      FtCheekSquintRight = 32_i64
      FtCheekSquintLeft = 33_i64
      FtCheekPuffRight = 34_i64
      FtCheekPuffLeft = 35_i64
      FtCheekSuckRight = 36_i64
      FtCheekSuckLeft = 37_i64
      FtJawOpen = 38_i64
      FtMouthClosed = 39_i64
      FtJawRight = 40_i64
      FtJawLeft = 41_i64
      FtJawForward = 42_i64
      FtJawBackward = 43_i64
      FtJawClench = 44_i64
      FtJawMandibleRaise = 45_i64
      FtLipSuckUpperRight = 46_i64
      FtLipSuckUpperLeft = 47_i64
      FtLipSuckLowerRight = 48_i64
      FtLipSuckLowerLeft = 49_i64
      FtLipSuckCornerRight = 50_i64
      FtLipSuckCornerLeft = 51_i64
      FtLipFunnelUpperRight = 52_i64
      FtLipFunnelUpperLeft = 53_i64
      FtLipFunnelLowerRight = 54_i64
      FtLipFunnelLowerLeft = 55_i64
      FtLipPuckerUpperRight = 56_i64
      FtLipPuckerUpperLeft = 57_i64
      FtLipPuckerLowerRight = 58_i64
      FtLipPuckerLowerLeft = 59_i64
      FtMouthUpperUpRight = 60_i64
      FtMouthUpperUpLeft = 61_i64
      FtMouthLowerDownRight = 62_i64
      FtMouthLowerDownLeft = 63_i64
      FtMouthUpperDeepenRight = 64_i64
      FtMouthUpperDeepenLeft = 65_i64
      FtMouthUpperRight = 66_i64
      FtMouthUpperLeft = 67_i64
      FtMouthLowerRight = 68_i64
      FtMouthLowerLeft = 69_i64
      FtMouthCornerPullRight = 70_i64
      FtMouthCornerPullLeft = 71_i64
      FtMouthCornerSlantRight = 72_i64
      FtMouthCornerSlantLeft = 73_i64
      FtMouthFrownRight = 74_i64
      FtMouthFrownLeft = 75_i64
      FtMouthStretchRight = 76_i64
      FtMouthStretchLeft = 77_i64
      FtMouthDimpleRight = 78_i64
      FtMouthDimpleLeft = 79_i64
      FtMouthRaiserUpper = 80_i64
      FtMouthRaiserLower = 81_i64
      FtMouthPressRight = 82_i64
      FtMouthPressLeft = 83_i64
      FtMouthTightenerRight = 84_i64
      FtMouthTightenerLeft = 85_i64
      FtTongueOut = 86_i64
      FtTongueUp = 87_i64
      FtTongueDown = 88_i64
      FtTongueRight = 89_i64
      FtTongueLeft = 90_i64
      FtTongueRoll = 91_i64
      FtTongueBlendDown = 92_i64
      FtTongueCurlUp = 93_i64
      FtTongueSquish = 94_i64
      FtTongueFlat = 95_i64
      FtTongueTwistRight = 96_i64
      FtTongueTwistLeft = 97_i64
      FtSoftPalateClose = 98_i64
      FtThroatSwallow = 99_i64
      FtNeckFlexRight = 100_i64
      FtNeckFlexLeft = 101_i64
      FtEyeClosed = 102_i64
      FtEyeWide = 103_i64
      FtEyeSquint = 104_i64
      FtEyeDilation = 105_i64
      FtEyeConstrict = 106_i64
      FtBrowDownRight = 107_i64
      FtBrowDownLeft = 108_i64
      FtBrowDown = 109_i64
      FtBrowUpRight = 110_i64
      FtBrowUpLeft = 111_i64
      FtBrowUp = 112_i64
      FtNoseSneer = 113_i64
      FtNasalDilation = 114_i64
      FtNasalConstrict = 115_i64
      FtCheekPuff = 116_i64
      FtCheekSuck = 117_i64
      FtCheekSquint = 118_i64
      FtLipSuckUpper = 119_i64
      FtLipSuckLower = 120_i64
      FtLipSuck = 121_i64
      FtLipFunnelUpper = 122_i64
      FtLipFunnelLower = 123_i64
      FtLipFunnel = 124_i64
      FtLipPuckerUpper = 125_i64
      FtLipPuckerLower = 126_i64
      FtLipPucker = 127_i64
      FtMouthUpperUp = 128_i64
      FtMouthLowerDown = 129_i64
      FtMouthOpen = 130_i64
      FtMouthRight = 131_i64
      FtMouthLeft = 132_i64
      FtMouthSmileRight = 133_i64
      FtMouthSmileLeft = 134_i64
      FtMouthSmile = 135_i64
      FtMouthSadRight = 136_i64
      FtMouthSadLeft = 137_i64
      FtMouthSad = 138_i64
      FtMouthStretch = 139_i64
      FtMouthDimple = 140_i64
      FtMouthTightener = 141_i64
      FtMouthPress = 142_i64
      FtMax = 143_i64
    end
    def get_blend_shape(blend_shape : BlendShapeEntry | Int) : Float64
      mb = ::Godot::MethodBinds::XRFaceTracker.mb_get_blend_shape
      val_0 = blend_shape.is_a?(Int) ? blend_shape.to_i64 : blend_shape.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_float(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_blend_shape(blend_shape : BlendShapeEntry | Int, weight : Float64) : Void
      mb = ::Godot::MethodBinds::XRFaceTracker.mb_set_blend_shape
      val_0 = blend_shape.is_a?(Int) ? blend_shape.to_i64 : blend_shape.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = weight.to_f64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_blend_shapes() : Godot::PackedFloat32Array
      mb = ::Godot::MethodBinds::XRFaceTracker.mb_get_blend_shapes
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(32, ret_buf.to_unsafe.as(Void*), Godot::PackedFloat32Array, destroy: true)
    end
    def set_blend_shapes(weights : Godot::PackedFloat32Array | ::Array(Float32)) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRFaceTracker.mb_set_blend_shapes
      pba_0 = Bridge.make_packed_array(32, weights)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(32, pba_0)
      end
    end
    # Property `blend_shapes` getter
    def blend_shapes
      get_blend_shapes
    end
    # Property `blend_shapes` setter
    def blend_shapes=(val)
      set_blend_shapes(val)
    end
  end
  module MethodBinds
    module XRHandModifier3D
      @@mb_set_hand_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hand_tracker : Void*
        addr = @@mb_set_hand_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandModifier3D", "set_hand_tracker", 3304788590_i64)
        @@mb_set_hand_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hand_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hand_tracker : Void*
        addr = @@mb_get_hand_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandModifier3D", "get_hand_tracker", 2002593661_i64)
        @@mb_get_hand_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_bone_update : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_bone_update : Void*
        addr = @@mb_set_bone_update
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandModifier3D", "set_bone_update", 3635701455_i64)
        @@mb_set_bone_update = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_bone_update : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_bone_update : Void*
        addr = @@mb_get_bone_update
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandModifier3D", "get_bone_update", 2873665691_i64)
        @@mb_get_bone_update = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRHandModifier3D < Godot::SkeletonModifier3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum BoneUpdate : Int64
      BoneUpdateFull = 0_i64
      BoneUpdateRotationOnly = 1_i64
      BoneUpdateMax = 2_i64
    end
    def set_hand_tracker(tracker_name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRHandModifier3D.mb_set_hand_tracker
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_hand_tracker() : String
      godot_call_str("get_hand_tracker")
    end
    def set_bone_update(bone_update : BoneUpdate | Int) : Void
      mb = ::Godot::MethodBinds::XRHandModifier3D.mb_set_bone_update
      val_0 = bone_update.is_a?(Int) ? bone_update.to_i64 : bone_update.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_bone_update() : BoneUpdate
      mb = ::Godot::MethodBinds::XRHandModifier3D.mb_get_bone_update
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, BoneUpdate)
    end
    # Property `hand_tracker` getter
    def hand_tracker
      get_hand_tracker
    end
    # Property `hand_tracker` setter
    def hand_tracker=(val)
      set_hand_tracker(val)
    end
    # Property `bone_update` getter
    def bone_update
      get_bone_update
    end
    # Property `bone_update` setter
    def bone_update=(val : Int | Enum)
      set_bone_update(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module XRHandTracker
      @@mb_set_has_tracking_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_has_tracking_data : Void*
        addr = @@mb_set_has_tracking_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "set_has_tracking_data", 2586408642_i64)
        @@mb_set_has_tracking_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_has_tracking_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_has_tracking_data : Void*
        addr = @@mb_get_has_tracking_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "get_has_tracking_data", 36873697_i64)
        @@mb_get_has_tracking_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_hand_tracking_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hand_tracking_source : Void*
        addr = @@mb_set_hand_tracking_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "set_hand_tracking_source", 2958308861_i64)
        @@mb_set_hand_tracking_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hand_tracking_source : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hand_tracking_source : Void*
        addr = @@mb_get_hand_tracking_source
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "get_hand_tracking_source", 2475045250_i64)
        @@mb_get_hand_tracking_source = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_hand_joint_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hand_joint_flags : Void*
        addr = @@mb_set_hand_joint_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "set_hand_joint_flags", 3028437365_i64)
        @@mb_set_hand_joint_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hand_joint_flags : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hand_joint_flags : Void*
        addr = @@mb_get_hand_joint_flags
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "get_hand_joint_flags", 1730972401_i64)
        @@mb_get_hand_joint_flags = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_hand_joint_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hand_joint_transform : Void*
        addr = @@mb_set_hand_joint_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "set_hand_joint_transform", 2529959613_i64)
        @@mb_set_hand_joint_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hand_joint_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hand_joint_transform : Void*
        addr = @@mb_get_hand_joint_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "get_hand_joint_transform", 1090840196_i64)
        @@mb_get_hand_joint_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_hand_joint_radius : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hand_joint_radius : Void*
        addr = @@mb_set_hand_joint_radius
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "set_hand_joint_radius", 2723659615_i64)
        @@mb_set_hand_joint_radius = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hand_joint_radius : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hand_joint_radius : Void*
        addr = @@mb_get_hand_joint_radius
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "get_hand_joint_radius", 3400025734_i64)
        @@mb_get_hand_joint_radius = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_hand_joint_linear_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hand_joint_linear_velocity : Void*
        addr = @@mb_set_hand_joint_linear_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "set_hand_joint_linear_velocity", 1978646737_i64)
        @@mb_set_hand_joint_linear_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hand_joint_linear_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hand_joint_linear_velocity : Void*
        addr = @@mb_get_hand_joint_linear_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "get_hand_joint_linear_velocity", 547240792_i64)
        @@mb_get_hand_joint_linear_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_hand_joint_angular_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_hand_joint_angular_velocity : Void*
        addr = @@mb_set_hand_joint_angular_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "set_hand_joint_angular_velocity", 1978646737_i64)
        @@mb_set_hand_joint_angular_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hand_joint_angular_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hand_joint_angular_velocity : Void*
        addr = @@mb_get_hand_joint_angular_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRHandTracker", "get_hand_joint_angular_velocity", 547240792_i64)
        @@mb_get_hand_joint_angular_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRHandTracker < Godot::XRPositionalTracker
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum HandTrackingSource : Int64
      HandTrackingSourceUnknown = 0_i64
      HandTrackingSourceUnobstructed = 1_i64
      HandTrackingSourceController = 2_i64
      HandTrackingSourceNotTracked = 3_i64
      HandTrackingSourceMax = 4_i64
    end
    enum HandJoint : Int64
      HandJointPalm = 0_i64
      HandJointWrist = 1_i64
      HandJointThumbMetacarpal = 2_i64
      HandJointThumbPhalanxProximal = 3_i64
      HandJointThumbPhalanxDistal = 4_i64
      HandJointThumbTip = 5_i64
      HandJointIndexFingerMetacarpal = 6_i64
      HandJointIndexFingerPhalanxProximal = 7_i64
      HandJointIndexFingerPhalanxIntermediate = 8_i64
      HandJointIndexFingerPhalanxDistal = 9_i64
      HandJointIndexFingerTip = 10_i64
      HandJointMiddleFingerMetacarpal = 11_i64
      HandJointMiddleFingerPhalanxProximal = 12_i64
      HandJointMiddleFingerPhalanxIntermediate = 13_i64
      HandJointMiddleFingerPhalanxDistal = 14_i64
      HandJointMiddleFingerTip = 15_i64
      HandJointRingFingerMetacarpal = 16_i64
      HandJointRingFingerPhalanxProximal = 17_i64
      HandJointRingFingerPhalanxIntermediate = 18_i64
      HandJointRingFingerPhalanxDistal = 19_i64
      HandJointRingFingerTip = 20_i64
      HandJointPinkyFingerMetacarpal = 21_i64
      HandJointPinkyFingerPhalanxProximal = 22_i64
      HandJointPinkyFingerPhalanxIntermediate = 23_i64
      HandJointPinkyFingerPhalanxDistal = 24_i64
      HandJointPinkyFingerTip = 25_i64
      HandJointMax = 26_i64
    end
    enum HandJointFlags : Int64
      HandJointFlagOrientationValid = 1_i64
      HandJointFlagOrientationTracked = 2_i64
      HandJointFlagPositionValid = 4_i64
      HandJointFlagPositionTracked = 8_i64
      HandJointFlagLinearVelocityValid = 16_i64
      HandJointFlagAngularVelocityValid = 32_i64
    end
    def set_has_tracking_data(has_data : Bool) : Void
      mb = ::Godot::MethodBinds::XRHandTracker.mb_set_has_tracking_data
      val_0 = has_data
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_has_tracking_data() : Bool
      mb = ::Godot::MethodBinds::XRHandTracker.mb_get_has_tracking_data
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_has_tracking_data`
    def get_has_tracking_data?() : Bool
      get_has_tracking_data()
    end
    def set_hand_tracking_source(source : HandTrackingSource | Int) : Void
      mb = ::Godot::MethodBinds::XRHandTracker.mb_set_hand_tracking_source
      val_0 = source.is_a?(Int) ? source.to_i64 : source.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hand_tracking_source() : HandTrackingSource
      mb = ::Godot::MethodBinds::XRHandTracker.mb_get_hand_tracking_source
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, HandTrackingSource)
    end
    def set_hand_joint_flags(joint : HandJoint | Int, flags : HandJointFlags | Int) : Void
      mb = ::Godot::MethodBinds::XRHandTracker.mb_set_hand_joint_flags
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = flags.is_a?(Int) ? flags.to_i64 : flags.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hand_joint_flags(joint : HandJoint | Int) : HandJointFlags
      mb = ::Godot::MethodBinds::XRHandTracker.mb_get_hand_joint_flags
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), HandJointFlags)
    end
    def set_hand_joint_transform(joint : HandJoint | Int, transform : Transform3D) : Void
      mb = ::Godot::MethodBinds::XRHandTracker.mb_set_hand_joint_transform
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = transform
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hand_joint_transform(joint : HandJoint | Int) : Transform3D
      mb = ::Godot::MethodBinds::XRHandTracker.mb_get_hand_joint_transform
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_val(mb, @pointer, args.to_unsafe.as(Void**), Transform3D)
    end
    def set_hand_joint_radius(joint : HandJoint | Int, radius : Float64) : Void
      mb = ::Godot::MethodBinds::XRHandTracker.mb_set_hand_joint_radius
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = radius.to_f64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hand_joint_radius(joint : HandJoint | Int) : Float64
      mb = ::Godot::MethodBinds::XRHandTracker.mb_get_hand_joint_radius
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_float(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def set_hand_joint_linear_velocity(joint : HandJoint | Int, linear_velocity : Vector3) : Void
      mb = ::Godot::MethodBinds::XRHandTracker.mb_set_hand_joint_linear_velocity
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = linear_velocity
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hand_joint_linear_velocity(joint : HandJoint | Int) : Vector3
      mb = ::Godot::MethodBinds::XRHandTracker.mb_get_hand_joint_linear_velocity
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_val(mb, @pointer, args.to_unsafe.as(Void**), Vector3)
    end
    def set_hand_joint_angular_velocity(joint : HandJoint | Int, angular_velocity : Vector3) : Void
      mb = ::Godot::MethodBinds::XRHandTracker.mb_set_hand_joint_angular_velocity
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = angular_velocity
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_hand_joint_angular_velocity(joint : HandJoint | Int) : Vector3
      mb = ::Godot::MethodBinds::XRHandTracker.mb_get_hand_joint_angular_velocity
      val_0 = joint.is_a?(Int) ? joint.to_i64 : joint.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_val(mb, @pointer, args.to_unsafe.as(Void**), Vector3)
    end
    # Property `has_tracking_data` getter
    def has_tracking_data
      get_has_tracking_data
    end
    def has_tracking_data?
      has_tracking_data
    end
    # Property `has_tracking_data` setter
    def has_tracking_data=(val)
      set_has_tracking_data(val)
    end
    # Property `hand_tracking_source` getter
    def hand_tracking_source
      get_hand_tracking_source
    end
    # Property `hand_tracking_source` setter
    def hand_tracking_source=(val : Int | Enum)
      set_hand_tracking_source(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module XRInterfaceExtension
      @@mb_get_color_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_color_texture : Void*
        addr = @@mb_get_color_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRInterfaceExtension", "get_color_texture", 529393457_i64)
        @@mb_get_color_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_depth_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_depth_texture : Void*
        addr = @@mb_get_depth_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRInterfaceExtension", "get_depth_texture", 529393457_i64)
        @@mb_get_depth_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_velocity_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_velocity_texture : Void*
        addr = @@mb_get_velocity_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRInterfaceExtension", "get_velocity_texture", 529393457_i64)
        @@mb_get_velocity_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_blit : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_blit : Void*
        addr = @@mb_add_blit
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRInterfaceExtension", "add_blit", 258596971_i64)
        @@mb_add_blit = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_render_target_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_render_target_texture : Void*
        addr = @@mb_get_render_target_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRInterfaceExtension", "get_render_target_texture", 41030802_i64)
        @@mb_get_render_target_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRInterfaceExtension < Godot::XRInterface
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_color_texture() : Int64
      mb = ::Godot::MethodBinds::XRInterfaceExtension.mb_get_color_texture
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_depth_texture() : Int64
      mb = ::Godot::MethodBinds::XRInterfaceExtension.mb_get_depth_texture
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def get_velocity_texture() : Int64
      mb = ::Godot::MethodBinds::XRInterfaceExtension.mb_get_velocity_texture
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def add_blit(render_target : Int64, src_rect : Rect2, dst_rect : Rect2i, use_layer : Bool, layer : Int64, apply_lens_distortion : Bool, eye_center : Vector2, k1 : Float64, k2 : Float64, upscale : Float64, aspect_ratio : Float64) : Void
      mb = ::Godot::MethodBinds::XRInterfaceExtension.mb_add_blit
      val_0 = render_target
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = src_rect
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = dst_rect
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = use_layer
      arg_3 = pointerof(val_3).as(Void*)
      val_4 = layer.to_i64
      arg_4 = pointerof(val_4).as(Void*)
      val_5 = apply_lens_distortion
      arg_5 = pointerof(val_5).as(Void*)
      val_6 = eye_center
      arg_6 = pointerof(val_6).as(Void*)
      val_7 = k1.to_f64
      arg_7 = pointerof(val_7).as(Void*)
      val_8 = k2.to_f64
      arg_8 = pointerof(val_8).as(Void*)
      val_9 = upscale.to_f64
      arg_9 = pointerof(val_9).as(Void*)
      val_10 = aspect_ratio.to_f64
      arg_10 = pointerof(val_10).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3, arg_4, arg_5, arg_6, arg_7, arg_8, arg_9, arg_10]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_render_target_texture(render_target : Int64) : Int64
      mb = ::Godot::MethodBinds::XRInterfaceExtension.mb_get_render_target_texture
      val_0 = render_target
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
    end
  end
  module MethodBinds
    module XROrigin3D
      @@mb_set_world_scale : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_world_scale : Void*
        addr = @@mb_set_world_scale
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XROrigin3D", "set_world_scale", 373806689_i64)
        @@mb_set_world_scale = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_world_scale : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_world_scale : Void*
        addr = @@mb_get_world_scale
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XROrigin3D", "get_world_scale", 1740695150_i64)
        @@mb_get_world_scale = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_current : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_current : Void*
        addr = @@mb_set_current
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XROrigin3D", "set_current", 2586408642_i64)
        @@mb_set_current = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_current : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_current : Void*
        addr = @@mb_is_current
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XROrigin3D", "is_current", 36873697_i64)
        @@mb_is_current = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XROrigin3D < Godot::Node3D
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def set_world_scale(world_scale : Float64) : Void
      mb = ::Godot::MethodBinds::XROrigin3D.mb_set_world_scale
      val_0 = world_scale.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_world_scale() : Float64
      mb = ::Godot::MethodBinds::XROrigin3D.mb_get_world_scale
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_current(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::XROrigin3D.mb_set_current
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def is_current() : Bool
      mb = ::Godot::MethodBinds::XROrigin3D.mb_is_current
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `is_current`
    def is_current?() : Bool
      is_current()
    end
    # Predicate alias for `is_current`
    def current?() : Bool
      is_current()
    end
    # Property `world_scale` getter
    def world_scale
      get_world_scale
    end
    # Property `world_scale` setter
    def world_scale=(val : Number)
      set_world_scale(val.to_f64)
    end
    # Property `current` getter
    def current
      is_current
    end
    # Property `current` setter
    def current=(val)
      set_current(val)
    end
  end
  module MethodBinds
    module XRPose
      @@mb_set_has_tracking_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_has_tracking_data : Void*
        addr = @@mb_set_has_tracking_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "set_has_tracking_data", 2586408642_i64)
        @@mb_set_has_tracking_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_has_tracking_data : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_has_tracking_data : Void*
        addr = @@mb_get_has_tracking_data
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "get_has_tracking_data", 36873697_i64)
        @@mb_get_has_tracking_data = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_name : Void*
        addr = @@mb_set_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "set_name", 3304788590_i64)
        @@mb_set_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_name : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_name : Void*
        addr = @@mb_get_name
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "get_name", 2002593661_i64)
        @@mb_get_name = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_transform : Void*
        addr = @@mb_set_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "set_transform", 2952846383_i64)
        @@mb_set_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_transform : Void*
        addr = @@mb_get_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "get_transform", 3229777777_i64)
        @@mb_get_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_adjusted_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_adjusted_transform : Void*
        addr = @@mb_get_adjusted_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "get_adjusted_transform", 3229777777_i64)
        @@mb_get_adjusted_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_linear_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_linear_velocity : Void*
        addr = @@mb_set_linear_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "set_linear_velocity", 3460891852_i64)
        @@mb_set_linear_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_linear_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_linear_velocity : Void*
        addr = @@mb_get_linear_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "get_linear_velocity", 3360562783_i64)
        @@mb_get_linear_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_angular_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_angular_velocity : Void*
        addr = @@mb_set_angular_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "set_angular_velocity", 3460891852_i64)
        @@mb_set_angular_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_angular_velocity : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_angular_velocity : Void*
        addr = @@mb_get_angular_velocity
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "get_angular_velocity", 3360562783_i64)
        @@mb_get_angular_velocity = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_tracking_confidence : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_tracking_confidence : Void*
        addr = @@mb_set_tracking_confidence
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "set_tracking_confidence", 4171656666_i64)
        @@mb_set_tracking_confidence = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_tracking_confidence : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_tracking_confidence : Void*
        addr = @@mb_get_tracking_confidence
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRPose", "get_tracking_confidence", 2064923680_i64)
        @@mb_get_tracking_confidence = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRPose < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum TrackingConfidence : Int64
      XrTrackingConfidenceNone = 0_i64
      XrTrackingConfidenceLow = 1_i64
      XrTrackingConfidenceHigh = 2_i64
    end
    def set_has_tracking_data(has_tracking_data : Bool) : Void
      mb = ::Godot::MethodBinds::XRPose.mb_set_has_tracking_data
      val_0 = has_tracking_data
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_has_tracking_data() : Bool
      mb = ::Godot::MethodBinds::XRPose.mb_get_has_tracking_data
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Predicate alias for `get_has_tracking_data`
    def get_has_tracking_data?() : Bool
      get_has_tracking_data()
    end
    def set_name(name : String) : Void
      if @destroyed
        _on_dead_engine_access!
        return
      elsif @pointer.null?
        return
      end
      begin
      mb = ::Godot::MethodBinds::XRPose.mb_set_name
      sn_0 = Bridge.make_string_name(name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    def get_name() : String
      godot_call_str("get_name")
    end
    def set_transform(transform : Transform3D) : Void
      mb = ::Godot::MethodBinds::XRPose.mb_set_transform
      val_0 = transform
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_transform() : Transform3D
      mb = ::Godot::MethodBinds::XRPose.mb_get_transform
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    def get_adjusted_transform() : Transform3D
      mb = ::Godot::MethodBinds::XRPose.mb_get_adjusted_transform
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    def set_linear_velocity(velocity : Vector3) : Void
      mb = ::Godot::MethodBinds::XRPose.mb_set_linear_velocity
      val_0 = velocity
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_linear_velocity() : Vector3
      mb = ::Godot::MethodBinds::XRPose.mb_get_linear_velocity
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    def set_angular_velocity(velocity : Vector3) : Void
      mb = ::Godot::MethodBinds::XRPose.mb_set_angular_velocity
      val_0 = velocity
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_angular_velocity() : Vector3
      mb = ::Godot::MethodBinds::XRPose.mb_get_angular_velocity
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Vector3)
    end
    def set_tracking_confidence(tracking_confidence : TrackingConfidence | Int) : Void
      mb = ::Godot::MethodBinds::XRPose.mb_set_tracking_confidence
      val_0 = tracking_confidence.is_a?(Int) ? tracking_confidence.to_i64 : tracking_confidence.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_tracking_confidence() : TrackingConfidence
      mb = ::Godot::MethodBinds::XRPose.mb_get_tracking_confidence
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, TrackingConfidence)
    end
    # Property `has_tracking_data` getter
    def has_tracking_data
      get_has_tracking_data
    end
    def has_tracking_data?
      has_tracking_data
    end
    # Property `has_tracking_data` setter
    def has_tracking_data=(val)
      set_has_tracking_data(val)
    end
    # Property `name` getter
    def name
      get_name
    end
    # Property `name` setter
    def name=(val)
      set_name(val)
    end
    # Property `transform` getter
    def transform
      get_transform
    end
    # Property `transform` setter
    def transform=(val)
      set_transform(val)
    end
    # Property `linear_velocity` getter
    def linear_velocity
      get_linear_velocity
    end
    # Property `linear_velocity` setter
    def linear_velocity=(val)
      set_linear_velocity(val)
    end
    # Property `angular_velocity` getter
    def angular_velocity
      get_angular_velocity
    end
    # Property `angular_velocity` setter
    def angular_velocity=(val)
      set_angular_velocity(val)
    end
    # Property `tracking_confidence` getter
    def tracking_confidence
      get_tracking_confidence
    end
    # Property `tracking_confidence` setter
    def tracking_confidence=(val : Int | Enum)
      set_tracking_confidence(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module XRServer
      @@mb_get_world_scale : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_world_scale : Void*
        addr = @@mb_get_world_scale
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_world_scale", 1740695150_i64)
        @@mb_get_world_scale = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_world_scale : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_world_scale : Void*
        addr = @@mb_set_world_scale
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "set_world_scale", 373806689_i64)
        @@mb_set_world_scale = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_world_origin : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_world_origin : Void*
        addr = @@mb_get_world_origin
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_world_origin", 3229777777_i64)
        @@mb_get_world_origin = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_world_origin : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_world_origin : Void*
        addr = @@mb_set_world_origin
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "set_world_origin", 2952846383_i64)
        @@mb_set_world_origin = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_reference_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_reference_frame : Void*
        addr = @@mb_get_reference_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_reference_frame", 3229777777_i64)
        @@mb_get_reference_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_clear_reference_frame : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_clear_reference_frame : Void*
        addr = @@mb_clear_reference_frame
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "clear_reference_frame", 3218959716_i64)
        @@mb_clear_reference_frame = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_center_on_hmd : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_center_on_hmd : Void*
        addr = @@mb_center_on_hmd
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "center_on_hmd", 1450904707_i64)
        @@mb_center_on_hmd = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_hmd_transform : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_hmd_transform : Void*
        addr = @@mb_get_hmd_transform
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_hmd_transform", 4183770049_i64)
        @@mb_get_hmd_transform = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_camera_locked_to_origin : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_camera_locked_to_origin : Void*
        addr = @@mb_set_camera_locked_to_origin
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "set_camera_locked_to_origin", 2586408642_i64)
        @@mb_set_camera_locked_to_origin = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_is_camera_locked_to_origin : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_is_camera_locked_to_origin : Void*
        addr = @@mb_is_camera_locked_to_origin
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "is_camera_locked_to_origin", 36873697_i64)
        @@mb_is_camera_locked_to_origin = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_interface : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_interface : Void*
        addr = @@mb_add_interface
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "add_interface", 1898711491_i64)
        @@mb_add_interface = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_interface_count : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_interface_count : Void*
        addr = @@mb_get_interface_count
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_interface_count", 3905245786_i64)
        @@mb_get_interface_count = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_interface : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_interface : Void*
        addr = @@mb_remove_interface
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "remove_interface", 1898711491_i64)
        @@mb_remove_interface = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_interface : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_interface : Void*
        addr = @@mb_get_interface
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_interface", 4237347919_i64)
        @@mb_get_interface = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_interfaces : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_interfaces : Void*
        addr = @@mb_get_interfaces
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_interfaces", 3995934104_i64)
        @@mb_get_interfaces = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_find_interface : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_find_interface : Void*
        addr = @@mb_find_interface
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "find_interface", 1395192955_i64)
        @@mb_find_interface = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_tracker : Void*
        addr = @@mb_add_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "add_tracker", 684804553_i64)
        @@mb_add_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_remove_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_remove_tracker : Void*
        addr = @@mb_remove_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "remove_tracker", 684804553_i64)
        @@mb_remove_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_trackers : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_trackers : Void*
        addr = @@mb_get_trackers
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_trackers", 3554694381_i64)
        @@mb_get_trackers = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_tracker : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_tracker : Void*
        addr = @@mb_get_tracker
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_tracker", 147382240_i64)
        @@mb_get_tracker = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_camera_projections : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_camera_projections : Void*
        addr = @@mb_get_camera_projections
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_camera_projections", 2969235509_i64)
        @@mb_get_camera_projections = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_camera_offsets : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_camera_offsets : Void*
        addr = @@mb_get_camera_offsets
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_camera_offsets", 689397652_i64)
        @@mb_get_camera_offsets = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_primary_interface : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_primary_interface : Void*
        addr = @@mb_get_primary_interface
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "get_primary_interface", 2143545064_i64)
        @@mb_get_primary_interface = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_primary_interface : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_primary_interface : Void*
        addr = @@mb_set_primary_interface
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRServer", "set_primary_interface", 1898711491_i64)
        @@mb_set_primary_interface = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRServer < Godot::Object
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum TrackerType : Int64
      TrackerCamera = 1_i64
      TrackerController = 2_i64
      TrackerBasestation = 4_i64
      TrackerAnchor = 8_i64
      TrackerHand = 16_i64
      TrackerBody = 32_i64
      TrackerFace = 64_i64
      TrackerAnyKnown = 127_i64
      TrackerUnknown = 128_i64
      TrackerAny = 255_i64
      TrackerHead = 1_i64
    end
    enum RotationMode : Int64
      ResetFullRotation = 0_i64
      ResetButKeepTilt = 1_i64
      DontResetRotation = 2_i64
    end
    def get_world_scale() : Float64
      mb = ::Godot::MethodBinds::XRServer.mb_get_world_scale
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Class-level singleton delegator for `get_world_scale`
    def self.get_world_scale() : Float64
      instance.get_world_scale()
    end
    def set_world_scale(scale : Float64) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_set_world_scale
      val_0 = scale.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `set_world_scale`
    def self.set_world_scale(scale : Float64) : Void
      instance.set_world_scale(scale)
    end
    def get_world_origin() : Transform3D
      mb = ::Godot::MethodBinds::XRServer.mb_get_world_origin
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    # Class-level singleton delegator for `get_world_origin`
    def self.get_world_origin() : Transform3D
      instance.get_world_origin()
    end
    def set_world_origin(world_origin : Transform3D) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_set_world_origin
      val_0 = world_origin
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `set_world_origin`
    def self.set_world_origin(world_origin : Transform3D) : Void
      instance.set_world_origin(world_origin)
    end
    def get_reference_frame() : Transform3D
      mb = ::Godot::MethodBinds::XRServer.mb_get_reference_frame
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    # Class-level singleton delegator for `get_reference_frame`
    def self.get_reference_frame() : Transform3D
      instance.get_reference_frame()
    end
    def clear_reference_frame() : Void
      mb = ::Godot::MethodBinds::XRServer.mb_clear_reference_frame
      godot_ptrcall_void(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Class-level singleton delegator for `clear_reference_frame`
    def self.clear_reference_frame() : Void
      instance.clear_reference_frame()
    end
    def center_on_hmd(rotation_mode : RotationMode | Int, keep_height : Bool) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_center_on_hmd
      val_0 = rotation_mode.is_a?(Int) ? rotation_mode.to_i64 : rotation_mode.value.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      val_1 = keep_height
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `center_on_hmd`
    def self.center_on_hmd(rotation_mode : RotationMode | Int, keep_height : Bool) : Void
      instance.center_on_hmd(rotation_mode, keep_height)
    end
    def get_hmd_transform() : Transform3D
      mb = ::Godot::MethodBinds::XRServer.mb_get_hmd_transform
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Transform3D)
    end
    # Class-level singleton delegator for `get_hmd_transform`
    def self.get_hmd_transform() : Transform3D
      instance.get_hmd_transform()
    end
    def set_camera_locked_to_origin(enabled : Bool) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_set_camera_locked_to_origin
      val_0 = enabled
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `set_camera_locked_to_origin`
    def self.set_camera_locked_to_origin(enabled : Bool) : Void
      instance.set_camera_locked_to_origin(enabled)
    end
    def is_camera_locked_to_origin() : Bool
      mb = ::Godot::MethodBinds::XRServer.mb_is_camera_locked_to_origin
      godot_ptrcall_bool(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Class-level singleton delegator for `is_camera_locked_to_origin`
    def self.is_camera_locked_to_origin() : Bool
      instance.is_camera_locked_to_origin()
    end
    # Predicate alias for `is_camera_locked_to_origin`
    def is_camera_locked_to_origin?() : Bool
      is_camera_locked_to_origin()
    end
    # Class-level singleton predicate delegator for `is_camera_locked_to_origin?`
    def self.is_camera_locked_to_origin?() : Bool
      instance.is_camera_locked_to_origin?()
    end
    # Predicate alias for `is_camera_locked_to_origin`
    def camera_locked_to_origin?() : Bool
      is_camera_locked_to_origin()
    end
    # Class-level singleton predicate delegator for `camera_locked_to_origin?`
    def self.camera_locked_to_origin?() : Bool
      instance.camera_locked_to_origin?()
    end
    def add_interface(interface : XRInterface?) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_add_interface
      arg_ptr_0 = interface ? interface.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `add_interface`
    def self.add_interface(interface : XRInterface?) : Void
      instance.add_interface(interface)
    end
    def get_interface_count() : Int64
      mb = ::Godot::MethodBinds::XRServer.mb_get_interface_count
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    # Class-level singleton delegator for `get_interface_count`
    def self.get_interface_count() : Int64
      instance.get_interface_count()
    end
    def remove_interface(interface : XRInterface?) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_remove_interface
      arg_ptr_0 = interface ? interface.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `remove_interface`
    def self.remove_interface(interface : XRInterface?) : Void
      instance.remove_interface(interface)
    end
    def get_interface(idx : Int64) : XRInterface
      mb = ::Godot::MethodBinds::XRServer.mb_get_interface
      val_0 = idx.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), XRInterface)
    end
    # Class-level singleton delegator for `get_interface`
    def self.get_interface(idx : Int64) : XRInterface
      instance.get_interface(idx)
    end
    # Nil-safe live accessor for `get_interface` (returns `nil` when null or freed)
    def get_interface?(idx : Int64) : XRInterface?
      get_interface(idx).if_alive
    end
    def self.get_interface?(idx : Int64) : XRInterface?
      instance.get_interface?(idx)
    end
    def get_interfaces() : Godot::GodotArray(Godot::Dictionary)
      mb = ::Godot::MethodBinds::XRServer.mb_get_interfaces
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Dictionary, destroy: true)
    end
    # Class-level singleton delegator for `get_interfaces`
    def self.get_interfaces() : Godot::GodotArray(Godot::Dictionary)
      instance.get_interfaces()
    end
    def find_interface(name : String) : XRInterface
      if @destroyed
        _on_dead_engine_access!
        return XRInterface._null_return
      elsif @pointer.null?
        return XRInterface._null_return
      end
      begin
      mb = ::Godot::MethodBinds::XRServer.mb_find_interface
      str_0 = Bridge.make_string(name)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), XRInterface)
      ensure
        Bridge.free_string(str_0)
      end
    end
    # Class-level singleton delegator for `find_interface`
    def self.find_interface(name : String) : XRInterface
      instance.find_interface(name)
    end
    # Nil-safe live accessor for `find_interface` (returns `nil` when null or freed)
    def find_interface?(name : String) : XRInterface?
      find_interface(name).if_alive
    end
    def self.find_interface?(name : String) : XRInterface?
      instance.find_interface?(name)
    end
    def add_tracker(tracker : XRTracker?) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_add_tracker
      arg_ptr_0 = tracker ? tracker.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `add_tracker`
    def self.add_tracker(tracker : XRTracker?) : Void
      instance.add_tracker(tracker)
    end
    def remove_tracker(tracker : XRTracker?) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_remove_tracker
      arg_ptr_0 = tracker ? tracker.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `remove_tracker`
    def self.remove_tracker(tracker : XRTracker?) : Void
      instance.remove_tracker(tracker)
    end
    def get_trackers(tracker_types : Int64) : Godot::Dictionary
      mb = ::Godot::MethodBinds::XRServer.mb_get_trackers
      val_0 = tracker_types.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_dictionary(ret_buf.to_unsafe.as(Void*), destroy: true)
    end
    # Class-level singleton delegator for `get_trackers`
    def self.get_trackers(tracker_types : Int64) : Godot::Dictionary
      instance.get_trackers(tracker_types)
    end
    def get_tracker(tracker_name : String) : XRTracker
      if @destroyed
        _on_dead_engine_access!
        return XRTracker._null_return
      elsif @pointer.null?
        return XRTracker._null_return
      end
      begin
      mb = ::Godot::MethodBinds::XRServer.mb_get_tracker
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      godot_ptrcall_obj(mb, @pointer, args.to_unsafe.as(Void**), XRTracker)
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    # Class-level singleton delegator for `get_tracker`
    def self.get_tracker(tracker_name : String) : XRTracker
      instance.get_tracker(tracker_name)
    end
    # Nil-safe live accessor for `get_tracker` (returns `nil` when null or freed)
    def get_tracker?(tracker_name : String) : XRTracker?
      get_tracker(tracker_name).if_alive
    end
    def self.get_tracker?(tracker_name : String) : XRTracker?
      instance.get_tracker?(tracker_name)
    end
    def get_camera_projections(tracker_name : String, aspect : Float64, near : Float64, far : Float64) : Godot::GodotArray(Godot::Projection)
      if @destroyed
        _on_dead_engine_access!
        return Godot::GodotArray(Godot::Projection).new
      elsif @pointer.null?
        return Godot::GodotArray(Godot::Projection).new
      end
      begin
      mb = ::Godot::MethodBinds::XRServer.mb_get_camera_projections
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      val_1 = aspect.to_f64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = near.to_f64
      arg_2 = pointerof(val_2).as(Void*)
      val_3 = far.to_f64
      arg_3 = pointerof(val_3).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2, arg_3]
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Projection, destroy: true)
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    # Class-level singleton delegator for `get_camera_projections`
    def self.get_camera_projections(tracker_name : String, aspect : Float64, near : Float64, far : Float64) : Godot::GodotArray(Godot::Projection)
      instance.get_camera_projections(tracker_name, aspect, near, far)
    end
    def get_camera_offsets(tracker_name : String) : Godot::GodotArray(Godot::Transform3D)
      if @destroyed
        _on_dead_engine_access!
        return Godot::GodotArray(Godot::Transform3D).new
      elsif @pointer.null?
        return Godot::GodotArray(Godot::Transform3D).new
      end
      begin
      mb = ::Godot::MethodBinds::XRServer.mb_get_camera_offsets
      sn_0 = Bridge.make_string_name(tracker_name)
      arg_0 = sn_0
      args = StaticArray[arg_0]
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Transform3D, destroy: true)
      ensure
        Bridge.free_string_name(sn_0)
      end
    end
    # Class-level singleton delegator for `get_camera_offsets`
    def self.get_camera_offsets(tracker_name : String) : Godot::GodotArray(Godot::Transform3D)
      instance.get_camera_offsets(tracker_name)
    end
    def get_primary_interface() : XRInterface
      mb = ::Godot::MethodBinds::XRServer.mb_get_primary_interface
      godot_ptrcall_obj(mb, @pointer, Pointer(Pointer(Void)).null, XRInterface)
    end
    # Class-level singleton delegator for `get_primary_interface`
    def self.get_primary_interface() : XRInterface
      instance.get_primary_interface()
    end
    # Nil-safe live accessor for `get_primary_interface` (returns `nil` when null or freed)
    def get_primary_interface?() : XRInterface?
      get_primary_interface().if_alive
    end
    def self.get_primary_interface?() : XRInterface?
      instance.get_primary_interface?()
    end
    # Nil-safe shorthand accessor for `get_primary_interface?`
    def primary_interface? : XRInterface?
      get_primary_interface?
    end
    def self.primary_interface? : XRInterface?
      instance.primary_interface?
    end
    def set_primary_interface(interface : XRInterface?) : Void
      mb = ::Godot::MethodBinds::XRServer.mb_set_primary_interface
      arg_ptr_0 = interface ? interface.live_pointer : Pointer(Void).null
      arg_0 = pointerof(arg_ptr_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    # Class-level singleton delegator for `set_primary_interface`
    def self.set_primary_interface(interface : XRInterface?) : Void
      instance.set_primary_interface(interface)
    end
    # Property `world_scale` getter
    def world_scale
      get_world_scale
    end
    def self.world_scale
      instance.world_scale
    end
    # Property `world_scale` setter
    def world_scale=(val : Number)
      set_world_scale(val.to_f64)
    end
    def self.world_scale=(val)
      instance.world_scale = val
    end
    # Property `world_origin` getter
    def world_origin
      get_world_origin
    end
    def self.world_origin
      instance.world_origin
    end
    # Property `world_origin` setter
    def world_origin=(val)
      set_world_origin(val)
    end
    def self.world_origin=(val)
      instance.world_origin = val
    end
    # Property `camera_locked_to_origin` getter
    def camera_locked_to_origin
      is_camera_locked_to_origin
    end
    def self.camera_locked_to_origin
      instance.camera_locked_to_origin
    end
    # Property `camera_locked_to_origin` setter
    def camera_locked_to_origin=(val)
      set_camera_locked_to_origin(val)
    end
    def self.camera_locked_to_origin=(val)
      instance.camera_locked_to_origin = val
    end
    # Property `primary_interface` getter
    def primary_interface
      get_primary_interface
    end
    def self.primary_interface
      instance.primary_interface
    end
    # Property `primary_interface` setter
    def primary_interface=(val)
      set_primary_interface(val)
    end
    def self.primary_interface=(val)
      instance.primary_interface = val
    end
    godot_signal reference_frame_changed
    godot_signal interface_added, String
    godot_signal interface_removed, String
    godot_signal tracker_added, String, Int64
    godot_signal tracker_updated, String, Int64
    godot_signal tracker_removed, String, Int64
    godot_signal world_origin_changed
  end
  module MethodBinds
    module XRVRS
      @@mb_get_vrs_min_radius : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_vrs_min_radius : Void*
        addr = @@mb_get_vrs_min_radius
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRVRS", "get_vrs_min_radius", 1740695150_i64)
        @@mb_get_vrs_min_radius = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_vrs_min_radius : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_vrs_min_radius : Void*
        addr = @@mb_set_vrs_min_radius
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRVRS", "set_vrs_min_radius", 373806689_i64)
        @@mb_set_vrs_min_radius = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_vrs_strength : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_vrs_strength : Void*
        addr = @@mb_get_vrs_strength
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRVRS", "get_vrs_strength", 1740695150_i64)
        @@mb_get_vrs_strength = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_vrs_strength : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_vrs_strength : Void*
        addr = @@mb_set_vrs_strength
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRVRS", "set_vrs_strength", 373806689_i64)
        @@mb_set_vrs_strength = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_vrs_render_region : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_vrs_render_region : Void*
        addr = @@mb_get_vrs_render_region
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRVRS", "get_vrs_render_region", 410525958_i64)
        @@mb_get_vrs_render_region = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_vrs_render_region : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_vrs_render_region : Void*
        addr = @@mb_set_vrs_render_region
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRVRS", "set_vrs_render_region", 1763793166_i64)
        @@mb_set_vrs_render_region = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_make_vrs_texture : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_make_vrs_texture : Void*
        addr = @@mb_make_vrs_texture
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("XRVRS", "make_vrs_texture", 3647044786_i64)
        @@mb_make_vrs_texture = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class XRVRS < Godot::Object
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def get_vrs_min_radius() : Float64
      mb = ::Godot::MethodBinds::XRVRS.mb_get_vrs_min_radius
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_vrs_min_radius(radius : Float64) : Void
      mb = ::Godot::MethodBinds::XRVRS.mb_set_vrs_min_radius
      val_0 = radius.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_vrs_strength() : Float64
      mb = ::Godot::MethodBinds::XRVRS.mb_get_vrs_strength
      godot_ptrcall_float(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def set_vrs_strength(strength : Float64) : Void
      mb = ::Godot::MethodBinds::XRVRS.mb_set_vrs_strength
      val_0 = strength.to_f64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_vrs_render_region() : Rect2i
      mb = ::Godot::MethodBinds::XRVRS.mb_get_vrs_render_region
      godot_ptrcall_val(mb, @pointer, Pointer(Pointer(Void)).null, Rect2i)
    end
    def set_vrs_render_region(render_region : Rect2i) : Void
      mb = ::Godot::MethodBinds::XRVRS.mb_set_vrs_render_region
      val_0 = render_region
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def make_vrs_texture(target_size : Vector2, eye_foci : Godot::PackedVector2Array | ::Array(Godot::Vector2)) : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::XRVRS.mb_make_vrs_texture
      val_0 = target_size
      arg_0 = pointerof(val_0).as(Void*)
      pba_1 = Bridge.make_packed_array(35, eye_foci)
      arg_1 = pba_1
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_godot_container(35, pba_1)
      end
    end
    # Property `vrs_min_radius` getter
    def vrs_min_radius
      get_vrs_min_radius
    end
    # Property `vrs_min_radius` setter
    def vrs_min_radius=(val : Number)
      set_vrs_min_radius(val.to_f64)
    end
    # Property `vrs_strength` getter
    def vrs_strength
      get_vrs_strength
    end
    # Property `vrs_strength` setter
    def vrs_strength=(val : Number)
      set_vrs_strength(val.to_f64)
    end
    # Property `vrs_render_region` getter
    def vrs_render_region
      get_vrs_render_region
    end
    # Property `vrs_render_region` setter
    def vrs_render_region=(val)
      set_vrs_render_region(val)
    end
  end
  module MethodBinds
    module ZIPPacker
      @@mb_open : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_open : Void*
        addr = @@mb_open
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "open", 1936816515_i64)
        @@mb_open = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_set_compression_level : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_set_compression_level : Void*
        addr = @@mb_set_compression_level
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "set_compression_level", 1286410249_i64)
        @@mb_set_compression_level = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_compression_level : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_compression_level : Void*
        addr = @@mb_get_compression_level
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "get_compression_level", 3905245786_i64)
        @@mb_get_compression_level = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_add_directory : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_add_directory : Void*
        addr = @@mb_add_directory
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "add_directory", 934773537_i64)
        @@mb_add_directory = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_start_file : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_start_file : Void*
        addr = @@mb_start_file
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "start_file", 4260848715_i64)
        @@mb_start_file = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_write_file : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_write_file : Void*
        addr = @@mb_write_file
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "write_file", 680677267_i64)
        @@mb_write_file = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_close_file : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_close_file : Void*
        addr = @@mb_close_file
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "close_file", 166280745_i64)
        @@mb_close_file = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_close : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_close : Void*
        addr = @@mb_close
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPPacker", "close", 166280745_i64)
        @@mb_close = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class ZIPPacker < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    enum ZipAppend : Int64
      AppendCreate = 0_i64
      AppendCreateafter = 1_i64
      AppendAddinzip = 2_i64
    end
    enum CompressionLevel : Int64
      CompressionDefault = -1_i64
      CompressionNone = 0_i64
      CompressionFast = 1_i64
      CompressionBest = 9_i64
    end
    def open(path : String, append : ZipAppend | Int = 0) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::ZIPPacker.mb_open
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      val_1 = append.is_a?(Int) ? append.to_i64 : append.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def set_compression_level(compression_level : Int64) : Void
      mb = ::Godot::MethodBinds::ZIPPacker.mb_set_compression_level
      val_0 = compression_level.to_i64
      arg_0 = pointerof(val_0).as(Void*)
      args = StaticArray[arg_0]
      godot_ptrcall_void(mb, @pointer, args.to_unsafe.as(Void**))
    end
    def get_compression_level() : Int64
      mb = ::Godot::MethodBinds::ZIPPacker.mb_get_compression_level
      godot_ptrcall_int(mb, @pointer, Pointer(Pointer(Void)).null)
    end
    def add_directory(path : String, permissions : Godot::FileAccess::UnixPermissionFlags | Int = 493, modified_time : Int64 = 0_i64) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::ZIPPacker.mb_add_directory
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      val_1 = permissions.is_a?(Int) ? permissions.to_i64 : permissions.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = modified_time.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def start_file(path : String, permissions : Godot::FileAccess::UnixPermissionFlags | Int = 420, modified_time : Int64 = 0_i64) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::ZIPPacker.mb_start_file
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      val_1 = permissions.is_a?(Int) ? permissions.to_i64 : permissions.value.to_i64
      arg_1 = pointerof(val_1).as(Void*)
      val_2 = modified_time.to_i64
      arg_2 = pointerof(val_2).as(Void*)
      args = StaticArray[arg_0, arg_1, arg_2]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def write_file(data : Godot::PackedByteArray | Bytes | ::Array(UInt8)) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::ZIPPacker.mb_write_file
      pba_0 = Bridge.make_packed_array(29, data)
      arg_0 = pba_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_godot_container(29, pba_0)
      end
    end
    def close_file() : Godot::Error
      mb = ::Godot::MethodBinds::ZIPPacker.mb_close_file
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::Error)
    end
    def close() : Godot::Error
      mb = ::Godot::MethodBinds::ZIPPacker.mb_close
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::Error)
    end
    # Property `compression_level` getter
    def compression_level
      get_compression_level
    end
    # Property `compression_level` setter
    def compression_level=(val : Int | Enum)
      set_compression_level(val.is_a?(Enum) ? val.value.to_i64 : val.to_i64)
    end
  end
  module MethodBinds
    module ZIPReader
      @@mb_open : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_open : Void*
        addr = @@mb_open
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPReader", "open", 166001499_i64)
        @@mb_open = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_close : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_close : Void*
        addr = @@mb_close
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPReader", "close", 166280745_i64)
        @@mb_close = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_files : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_files : Void*
        addr = @@mb_get_files
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPReader", "get_files", 2981934095_i64)
        @@mb_get_files = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_read_file : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_read_file : Void*
        addr = @@mb_read_file
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPReader", "read_file", 740857591_i64)
        @@mb_read_file = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_file_exists : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_file_exists : Void*
        addr = @@mb_file_exists
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPReader", "file_exists", 35364943_i64)
        @@mb_file_exists = ptr.address.to_u64 unless ptr.null?
        ptr
      end
      @@mb_get_compression_level : UInt64 = 0_u64
      @[AlwaysInline]
      def self.mb_get_compression_level : Void*
        addr = @@mb_get_compression_level
        return Pointer(Void).new(addr) if addr != 0_u64
        ptr = ::Godot::Bridge.get_method_bind("ZIPReader", "get_compression_level", 3694577386_i64)
        @@mb_get_compression_level = ptr.address.to_u64 unless ptr.null?
        ptr
      end
    end
  end
  class ZIPReader < Godot::RefCounted
    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
    end
    def open(path : String) : Godot::Error
      if @destroyed
        _on_dead_engine_access!
        return Godot::Error.new(0_i64)
      elsif @pointer.null?
        return Godot::Error.new(0_i64)
      end
      begin
      mb = ::Godot::MethodBinds::ZIPReader.mb_open
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      args = StaticArray[arg_0]
      godot_ptrcall_enum(mb, @pointer, args.to_unsafe.as(Void**), Godot::Error)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def close() : Godot::Error
      mb = ::Godot::MethodBinds::ZIPReader.mb_close
      godot_ptrcall_enum(mb, @pointer, Pointer(Pointer(Void)).null, Godot::Error)
    end
    def get_files() : Godot::PackedStringArray
      mb = ::Godot::MethodBinds::ZIPReader.mb_get_files
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, Pointer(Pointer(Void)).null, ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(34, ret_buf.to_unsafe.as(Void*), Godot::PackedStringArray, destroy: true)
    end
    def read_file(path : String, case_sensitive : Bool = true) : Godot::PackedByteArray
      if @destroyed
        _on_dead_engine_access!
        return Godot::PackedByteArray.new
      elsif @pointer.null?
        return Godot::PackedByteArray.new
      end
      begin
      mb = ::Godot::MethodBinds::ZIPReader.mb_read_file
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      val_1 = case_sensitive
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_buf.to_unsafe.as(Void*))
      Bridge.unpack_packed_array(29, ret_buf.to_unsafe.as(Void*), Godot::PackedByteArray, destroy: true)
      ensure
        Bridge.free_string(str_0)
      end
    end
    def file_exists(path : String, case_sensitive : Bool = true) : Bool
      if @destroyed
        _on_dead_engine_access!
        return false
      elsif @pointer.null?
        return false
      end
      begin
      mb = ::Godot::MethodBinds::ZIPReader.mb_file_exists
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      val_1 = case_sensitive
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_bool(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
    # Predicate alias for `file_exists`
    def file_exists?(path : String, case_sensitive : Bool = true) : Bool
      file_exists(path, case_sensitive)
    end
    def get_compression_level(path : String, case_sensitive : Bool = true) : Int64
      if @destroyed
        _on_dead_engine_access!
        return 0_i64
      elsif @pointer.null?
        return 0_i64
      end
      begin
      mb = ::Godot::MethodBinds::ZIPReader.mb_get_compression_level
      str_0 = Bridge.make_string(path)
      arg_0 = str_0
      val_1 = case_sensitive
      arg_1 = pointerof(val_1).as(Void*)
      args = StaticArray[arg_0, arg_1]
      godot_ptrcall_int(mb, @pointer, args.to_unsafe.as(Void**))
      ensure
        Bridge.free_string(str_0)
      end
    end
  end
end

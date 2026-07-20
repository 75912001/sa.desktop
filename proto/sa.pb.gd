class_name PB
extends Node

#
# BSD 3-Clause License
#
# Copyright (c) 2018 - 2026, Oleg Malyavkin
# All rights reserved.
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions are met:
#
# * Redistributions of source code must retain the above copyright notice, this
#   list of conditions and the following disclaimer.
#
# * Redistributions in binary form must reproduce the above copyright notice,
#   this list of conditions and the following disclaimer in the documentation
#   and/or other materials provided with the distribution.
#
# * Neither the name of the copyright holder nor the names of its
#   contributors may be used to endorse or promote products derived from
#   this software without specific prior written permission.
#
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
# AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
# IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
# DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
# FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
# DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
# SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
# CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
# OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
# OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

# DEBUG_TAB redefine this "  " if you need, example: const DEBUG_TAB = "\t"

const PROTO_VERSION = 3

const DEBUG_TAB : String = "  "

enum PB_ERR {
	NO_ERRORS = 0,
	VARINT_NOT_FOUND = -1,
	REPEATED_COUNT_NOT_FOUND = -2,
	REPEATED_COUNT_MISMATCH = -3,
	LENGTHDEL_SIZE_NOT_FOUND = -4,
	LENGTHDEL_SIZE_MISMATCH = -5,
	PACKAGE_SIZE_MISMATCH = -6,
	UNDEFINED_STATE = -7,
	PARSE_INCOMPLETE = -8,
	REQUIRED_FIELDS = -9
}

enum PB_DATA_TYPE {
	INT32 = 0,
	SINT32 = 1,
	UINT32 = 2,
	INT64 = 3,
	SINT64 = 4,
	UINT64 = 5,
	BOOL = 6,
	ENUM = 7,
	FIXED32 = 8,
	SFIXED32 = 9,
	FLOAT = 10,
	FIXED64 = 11,
	SFIXED64 = 12,
	DOUBLE = 13,
	STRING = 14,
	BYTES = 15,
	MESSAGE = 16,
	MAP = 17
}

const DEFAULT_VALUES_2 = {
	PB_DATA_TYPE.INT32: null,
	PB_DATA_TYPE.SINT32: null,
	PB_DATA_TYPE.UINT32: null,
	PB_DATA_TYPE.INT64: null,
	PB_DATA_TYPE.SINT64: null,
	PB_DATA_TYPE.UINT64: null,
	PB_DATA_TYPE.BOOL: null,
	PB_DATA_TYPE.ENUM: null,
	PB_DATA_TYPE.FIXED32: null,
	PB_DATA_TYPE.SFIXED32: null,
	PB_DATA_TYPE.FLOAT: null,
	PB_DATA_TYPE.FIXED64: null,
	PB_DATA_TYPE.SFIXED64: null,
	PB_DATA_TYPE.DOUBLE: null,
	PB_DATA_TYPE.STRING: null,
	PB_DATA_TYPE.BYTES: null,
	PB_DATA_TYPE.MESSAGE: null,
	PB_DATA_TYPE.MAP: null
}

const DEFAULT_VALUES_3 = {
	PB_DATA_TYPE.INT32: 0,
	PB_DATA_TYPE.SINT32: 0,
	PB_DATA_TYPE.UINT32: 0,
	PB_DATA_TYPE.INT64: 0,
	PB_DATA_TYPE.SINT64: 0,
	PB_DATA_TYPE.UINT64: 0,
	PB_DATA_TYPE.BOOL: false,
	PB_DATA_TYPE.ENUM: 0,
	PB_DATA_TYPE.FIXED32: 0,
	PB_DATA_TYPE.SFIXED32: 0,
	PB_DATA_TYPE.FLOAT: 0.0,
	PB_DATA_TYPE.FIXED64: 0,
	PB_DATA_TYPE.SFIXED64: 0,
	PB_DATA_TYPE.DOUBLE: 0.0,
	PB_DATA_TYPE.STRING: "",
	PB_DATA_TYPE.BYTES: [],
	PB_DATA_TYPE.MESSAGE: null,
	PB_DATA_TYPE.MAP: []
}

enum PB_TYPE {
	VARINT = 0,
	FIX64 = 1,
	LENGTHDEL = 2,
	STARTGROUP = 3,
	ENDGROUP = 4,
	FIX32 = 5,
	UNDEFINED = 8
}

enum PB_RULE {
	OPTIONAL = 0,
	REQUIRED = 1,
	REPEATED = 2,
	RESERVED = 3
}

enum PB_SERVICE_STATE {
	FILLED = 0,
	UNFILLED = 1
}

class PBField:
	extends RefCounted
	func _init(a_name : String, a_type : int, a_rule : int, a_tag : int, packed : bool, a_value = null):
		name = a_name
		type = a_type
		rule = a_rule
		tag = a_tag
		option_packed = packed
		value = a_value

	var name : String
	var type : int
	var rule : int
	var tag : int
	var option_packed : bool
	var value
	var is_map_field : bool = false
	var option_default : bool = false

class PBTypeTag:
	extends RefCounted
	var ok : bool = false
	var type : int
	var tag : int
	var offset : int

class PBServiceField:
	extends RefCounted
	var field : PBField
	var func_ref = null
	var state : int = PB_SERVICE_STATE.UNFILLED

class PBPacker:
	static func convert_signed(n : int) -> int:
		if n < -2147483648:
			return (n << 1) ^ (n >> 63)
		else:
			return (n << 1) ^ (n >> 31)

	static func deconvert_signed(n : int) -> int:
		if n & 0x01:
			return ~(n >> 1)
		else:
			return (n >> 1)

	static func pack_varint(value) -> PackedByteArray:
		var varint : PackedByteArray = PackedByteArray()
		if typeof(value) == TYPE_BOOL:
			if value:
				value = 1
			else:
				value = 0
		for _i in range(9):
			var b = value & 0x7F
			value >>= 7
			if value:
				varint.append(b | 0x80)
			else:
				varint.append(b)
				break
		if varint.size() == 9 && (varint[8] & 0x80 != 0):
			varint.append(0x01)
		return varint

	static func pack_bytes(value, count : int, data_type : int) -> PackedByteArray:
		var bytes : PackedByteArray = PackedByteArray()
		if data_type == PB_DATA_TYPE.FLOAT:
			var spb : StreamPeerBuffer = StreamPeerBuffer.new()
			spb.put_float(value)
			bytes = spb.get_data_array()
		elif data_type == PB_DATA_TYPE.DOUBLE:
			var spb : StreamPeerBuffer = StreamPeerBuffer.new()
			spb.put_double(value)
			bytes = spb.get_data_array()
		else:
			for _i in range(count):
				bytes.append(value & 0xFF)
				value >>= 8
		return bytes

	static func unpack_bytes(bytes : PackedByteArray, index : int, count : int, data_type : int):
		if data_type == PB_DATA_TYPE.FLOAT:
			return bytes.decode_float(index)
		elif data_type == PB_DATA_TYPE.DOUBLE:
			return bytes.decode_double(index)
		elif data_type == PB_DATA_TYPE.FIXED32:
			return bytes.decode_u32(index)
		elif data_type == PB_DATA_TYPE.SFIXED32:
			return bytes.decode_s32(index)
		elif data_type == PB_DATA_TYPE.FIXED64:
			return bytes.decode_u64(index)
		elif data_type == PB_DATA_TYPE.SFIXED64:
			return bytes.decode_s64(index)
		else:
			var value : int = 0
			for i in range(count):
				value |= bytes[index + i] << (8 * i)
			return value

	static func unpack_varint(varint_bytes) -> int:
		var value : int = 0
		var i: int = varint_bytes.size() - 1
		while i > -1:
			value = (value << 7) | (varint_bytes[i] & 0x7F)
			i -= 1
		return value

	static func pack_type_tag(type : int, tag : int) -> PackedByteArray:
		return pack_varint((tag << 3) | type)

	static func isolate_varint(bytes : PackedByteArray, index : int) -> PackedByteArray:
		var i: int = index
		while i <= index + 10 && i < bytes.size(): # Protobuf varint max size is 10 bytes
			if !(bytes[i] & 0x80):
				return bytes.slice(index, i + 1)
			i += 1
		return [] # Unreachable

	static func unpack_type_tag(bytes : PackedByteArray, index : int) -> PBTypeTag:
		var varint_bytes : PackedByteArray = isolate_varint(bytes, index)
		var result : PBTypeTag = PBTypeTag.new()
		if varint_bytes.size() != 0:
			result.ok = true
			result.offset = varint_bytes.size()
			var unpacked : int = unpack_varint(varint_bytes)
			result.type = unpacked & 0x07
			result.tag = unpacked >> 3
		return result

	static func pack_length_delimeted(type : int, tag : int, bytes : PackedByteArray) -> PackedByteArray:
		var result : PackedByteArray = pack_type_tag(type, tag)
		result.append_array(pack_varint(bytes.size()))
		result.append_array(bytes)
		return result

	static func pb_type_from_data_type(data_type : int) -> int:
		if data_type == PB_DATA_TYPE.INT32 || data_type == PB_DATA_TYPE.SINT32 || data_type == PB_DATA_TYPE.UINT32 || data_type == PB_DATA_TYPE.INT64 || data_type == PB_DATA_TYPE.SINT64 || data_type == PB_DATA_TYPE.UINT64 || data_type == PB_DATA_TYPE.BOOL || data_type == PB_DATA_TYPE.ENUM:
			return PB_TYPE.VARINT
		elif data_type == PB_DATA_TYPE.FIXED32 || data_type == PB_DATA_TYPE.SFIXED32 || data_type == PB_DATA_TYPE.FLOAT:
			return PB_TYPE.FIX32
		elif data_type == PB_DATA_TYPE.FIXED64 || data_type == PB_DATA_TYPE.SFIXED64 || data_type == PB_DATA_TYPE.DOUBLE:
			return PB_TYPE.FIX64
		elif data_type == PB_DATA_TYPE.STRING || data_type == PB_DATA_TYPE.BYTES || data_type == PB_DATA_TYPE.MESSAGE || data_type == PB_DATA_TYPE.MAP:
			return PB_TYPE.LENGTHDEL
		else:
			return PB_TYPE.UNDEFINED

	static func pack_field(field : PBField) -> PackedByteArray:
		var type : int = pb_type_from_data_type(field.type)
		var type_copy : int = type
		if field.rule == PB_RULE.REPEATED && field.option_packed:
			type = PB_TYPE.LENGTHDEL
		var head : PackedByteArray = pack_type_tag(type, field.tag)
		var data : PackedByteArray = PackedByteArray()
		if type == PB_TYPE.VARINT:
			var value
			if field.rule == PB_RULE.REPEATED:
				for v in field.value:
					data.append_array(head)
					if field.type == PB_DATA_TYPE.SINT32 || field.type == PB_DATA_TYPE.SINT64:
						value = convert_signed(v)
					else:
						value = v
					data.append_array(pack_varint(value))
				return data
			else:
				if field.type == PB_DATA_TYPE.SINT32 || field.type == PB_DATA_TYPE.SINT64:
					value = convert_signed(field.value)
				else:
					value = field.value
				data = pack_varint(value)
		elif type == PB_TYPE.FIX32:
			if field.rule == PB_RULE.REPEATED:
				for v in field.value:
					data.append_array(head)
					data.append_array(pack_bytes(v, 4, field.type))
				return data
			else:
				data.append_array(pack_bytes(field.value, 4, field.type))
		elif type == PB_TYPE.FIX64:
			if field.rule == PB_RULE.REPEATED:
				for v in field.value:
					data.append_array(head)
					data.append_array(pack_bytes(v, 8, field.type))
				return data
			else:
				data.append_array(pack_bytes(field.value, 8, field.type))
		elif type == PB_TYPE.LENGTHDEL:
			if field.rule == PB_RULE.REPEATED:
				if type_copy == PB_TYPE.VARINT:
					if field.type == PB_DATA_TYPE.SINT32 || field.type == PB_DATA_TYPE.SINT64:
						var signed_value : int
						for v in field.value:
							signed_value = convert_signed(v)
							data.append_array(pack_varint(signed_value))
					else:
						for v in field.value:
							data.append_array(pack_varint(v))
					return pack_length_delimeted(type, field.tag, data)
				elif type_copy == PB_TYPE.FIX32:
					for v in field.value:
						data.append_array(pack_bytes(v, 4, field.type))
					return pack_length_delimeted(type, field.tag, data)
				elif type_copy == PB_TYPE.FIX64:
					for v in field.value:
						data.append_array(pack_bytes(v, 8, field.type))
					return pack_length_delimeted(type, field.tag, data)
				elif field.type == PB_DATA_TYPE.STRING:
					for v in field.value:
						var obj = v.to_utf8_buffer()
						data.append_array(pack_length_delimeted(type, field.tag, obj))
					return data
				elif field.type == PB_DATA_TYPE.BYTES:
					for v in field.value:
						data.append_array(pack_length_delimeted(type, field.tag, v))
					return data
				elif typeof(field.value[0]) == TYPE_OBJECT:
					for v in field.value:
						var obj : PackedByteArray = v.to_bytes()
						data.append_array(pack_length_delimeted(type, field.tag, obj))
					return data
			else:
				if field.type == PB_DATA_TYPE.STRING:
					var str_bytes : PackedByteArray = field.value.to_utf8_buffer()
					if PROTO_VERSION == 2 || (PROTO_VERSION == 3 && str_bytes.size() > 0):
						data.append_array(str_bytes)
						return pack_length_delimeted(type, field.tag, data)
				if field.type == PB_DATA_TYPE.BYTES:
					if PROTO_VERSION == 2 || (PROTO_VERSION == 3 && field.value.size() > 0):
						data.append_array(field.value)
						return pack_length_delimeted(type, field.tag, data)
				elif typeof(field.value) == TYPE_OBJECT:
					var obj : PackedByteArray = field.value.to_bytes()
					if obj.size() > 0:
						data.append_array(obj)
					return pack_length_delimeted(type, field.tag, data)
				else:
					pass
		if data.size() > 0:
			head.append_array(data)
			return head
		else:
			return data

	static func skip_unknown_field(bytes : PackedByteArray, offset : int, type : int) -> int:
		if type == PB_TYPE.VARINT:
			return offset + isolate_varint(bytes, offset).size()
		if type == PB_TYPE.FIX64:
			return offset + 8
		if type == PB_TYPE.LENGTHDEL:
			var length_bytes : PackedByteArray = isolate_varint(bytes, offset)
			var length : int = unpack_varint(length_bytes)
			return offset + length_bytes.size() + length
		if type == PB_TYPE.FIX32:
			return offset + 4
		return PB_ERR.UNDEFINED_STATE

	static func unpack_field(bytes : PackedByteArray, offset : int, field : PBField, type : int, message_func_ref) -> int:
		if field.rule == PB_RULE.REPEATED && type != PB_TYPE.LENGTHDEL && field.option_packed:
			var count = isolate_varint(bytes, offset)
			if count.size() > 0:
				offset += count.size()
				count = unpack_varint(count)
				if type == PB_TYPE.VARINT:
					var val
					var counter = offset + count
					while offset < counter:
						val = isolate_varint(bytes, offset)
						if val.size() > 0:
							offset += val.size()
							val = unpack_varint(val)
							if field.type == PB_DATA_TYPE.SINT32 || field.type == PB_DATA_TYPE.SINT64:
								val = deconvert_signed(val)
							elif field.type == PB_DATA_TYPE.BOOL:
								if val:
									val = true
								else:
									val = false
							field.value.append(val)
						else:
							return PB_ERR.REPEATED_COUNT_MISMATCH
					return offset
				elif type == PB_TYPE.FIX32 || type == PB_TYPE.FIX64:
					var type_size
					if type == PB_TYPE.FIX32:
						type_size = 4
					else:
						type_size = 8
					var val
					var counter = offset + count
					while offset < counter:
						if (offset + type_size) > bytes.size():
							return PB_ERR.REPEATED_COUNT_MISMATCH
						val = unpack_bytes(bytes, offset, type_size, field.type)
						offset += type_size
						field.value.append(val)
					return offset
			else:
				return PB_ERR.REPEATED_COUNT_NOT_FOUND
		else:
			if type == PB_TYPE.VARINT:
				var val = isolate_varint(bytes, offset)
				if val.size() > 0:
					offset += val.size()
					val = unpack_varint(val)
					if field.type == PB_DATA_TYPE.SINT32 || field.type == PB_DATA_TYPE.SINT64:
						val = deconvert_signed(val)
					elif field.type == PB_DATA_TYPE.BOOL:
						if val:
							val = true
						else:
							val = false
					if field.rule == PB_RULE.REPEATED:
						field.value.append(val)
					else:
						field.value = val
				else:
					return PB_ERR.VARINT_NOT_FOUND
				return offset
			elif type == PB_TYPE.FIX32 || type == PB_TYPE.FIX64:
				var type_size
				if type == PB_TYPE.FIX32:
					type_size = 4
				else:
					type_size = 8
				var val
				if (offset + type_size) > bytes.size():
					return PB_ERR.REPEATED_COUNT_MISMATCH
				val = unpack_bytes(bytes, offset, type_size, field.type)
				offset += type_size
				if field.rule == PB_RULE.REPEATED:
					field.value.append(val)
				else:
					field.value = val
				return offset
			elif type == PB_TYPE.LENGTHDEL:
				var inner_size = isolate_varint(bytes, offset)
				if inner_size.size() > 0:
					offset += inner_size.size()
					inner_size = unpack_varint(inner_size)
					if inner_size >= 0:
						if inner_size + offset > bytes.size():
							return PB_ERR.LENGTHDEL_SIZE_MISMATCH
						if message_func_ref != null:
							var message = message_func_ref.call()
							if inner_size > 0:
								var sub_offset = message.from_bytes(bytes, offset, inner_size + offset)
								if sub_offset > 0:
									if sub_offset - offset >= inner_size:
										offset = sub_offset
										return offset
									else:
										return PB_ERR.LENGTHDEL_SIZE_MISMATCH
								return sub_offset
							else:
								return offset
						elif field.type == PB_DATA_TYPE.STRING:
							var str_bytes : PackedByteArray = bytes.slice(offset, inner_size + offset)
							if field.rule == PB_RULE.REPEATED:
								field.value.append(str_bytes.get_string_from_utf8())
							else:
								field.value = str_bytes.get_string_from_utf8()
							return offset + inner_size
						elif field.type == PB_DATA_TYPE.BYTES:
							var val_bytes : PackedByteArray = bytes.slice(offset, inner_size + offset)
							if field.rule == PB_RULE.REPEATED:
								field.value.append(val_bytes)
							else:
								field.value = val_bytes
							return offset + inner_size
					else:
						return PB_ERR.LENGTHDEL_SIZE_NOT_FOUND
				else:
					return PB_ERR.LENGTHDEL_SIZE_NOT_FOUND
		return PB_ERR.UNDEFINED_STATE

	static func unpack_message(data, bytes : PackedByteArray, offset : int, limit : int) -> int:
		while true:
			var tt : PBTypeTag = unpack_type_tag(bytes, offset)
			if tt.ok:
				offset += tt.offset
				if data.has(tt.tag):
					var service : PBServiceField = data[tt.tag]
					var type : int = pb_type_from_data_type(service.field.type)
					if type == tt.type || (tt.type == PB_TYPE.LENGTHDEL && service.field.rule == PB_RULE.REPEATED && service.field.option_packed):
						var res : int = unpack_field(bytes, offset, service.field, type, service.func_ref)
						if res > 0:
							service.state = PB_SERVICE_STATE.FILLED
							offset = res
							if offset == limit:
								return offset
							elif offset > limit:
								return PB_ERR.PACKAGE_SIZE_MISMATCH
						elif res < 0:
							return res
						else:
							break
				else:
					var res : int = skip_unknown_field(bytes, offset, tt.type)
					if res > 0:
						offset = res
						if offset == limit:
							return offset
						elif offset > limit:
							return PB_ERR.PACKAGE_SIZE_MISMATCH
					elif res < 0:
						return res
					else:
						break
			else:
				return offset
		return PB_ERR.UNDEFINED_STATE

	static func pack_message(data) -> PackedByteArray:
		var DEFAULT_VALUES
		if PROTO_VERSION == 2:
			DEFAULT_VALUES = DEFAULT_VALUES_2
		elif PROTO_VERSION == 3:
			DEFAULT_VALUES = DEFAULT_VALUES_3
		var result : PackedByteArray = PackedByteArray()
		var keys : Array = data.keys()
		keys.sort()
		for i in keys:
			if data[i].field.value != null:
				if data[i].state == PB_SERVICE_STATE.UNFILLED \
				&& !data[i].field.is_map_field \
				&& typeof(data[i].field.value) == typeof(DEFAULT_VALUES[data[i].field.type]) \
				&& data[i].field.value == DEFAULT_VALUES[data[i].field.type]:
					continue
				elif data[i].field.rule == PB_RULE.REPEATED && data[i].field.value.size() == 0:
					continue
				result.append_array(pack_field(data[i].field))
			elif data[i].field.rule == PB_RULE.REQUIRED:
				print("Error: required field is not filled: Tag:", data[i].field.tag)
				return PackedByteArray()
		return result

	static func check_required(data) -> bool:
		var keys : Array = data.keys()
		for i in keys:
			if data[i].field.rule == PB_RULE.REQUIRED && data[i].state == PB_SERVICE_STATE.UNFILLED:
				return false
		return true

	static func construct_map(key_values):
		var result = {}
		for kv in key_values:
			result[kv.get_key()] = kv.get_value()
		return result

	static func tabulate(text : String, nesting : int) -> String:
		var tab : String = ""
		for _i in range(nesting):
			tab += DEBUG_TAB
		return tab + text

	static func value_to_string(value, field : PBField, nesting : int) -> String:
		var result : String = ""
		var text : String
		if field.type == PB_DATA_TYPE.MESSAGE:
			result += "{"
			nesting += 1
			text = message_to_string(value.data, nesting)
			if text != "":
				result += "\n" + text
				nesting -= 1
				result += tabulate("}", nesting)
			else:
				nesting -= 1
				result += "}"
		elif field.type == PB_DATA_TYPE.BYTES:
			result += "<"
			for i in range(value.size()):
				result += str(value[i])
				if i != (value.size() - 1):
					result += ", "
			result += ">"
		elif field.type == PB_DATA_TYPE.STRING:
			result += "\"" + value + "\""
		elif field.type == PB_DATA_TYPE.ENUM:
			result += "ENUM::" + str(value)
		else:
			result += str(value)
		return result

	static func field_to_string(field : PBField, nesting : int) -> String:
		var result : String = tabulate(field.name + ": ", nesting)
		if field.type == PB_DATA_TYPE.MAP:
			if field.value.size() > 0:
				result += "(\n"
				nesting += 1
				for i in range(field.value.size()):
					var local_key_value = field.value[i].data[1].field
					result += tabulate(value_to_string(local_key_value.value, local_key_value, nesting), nesting) + ": "
					local_key_value = field.value[i].data[2].field
					result += value_to_string(local_key_value.value, local_key_value, nesting)
					if i != (field.value.size() - 1):
						result += ","
					result += "\n"
				nesting -= 1
				result += tabulate(")", nesting)
			else:
				result += "()"
		elif field.rule == PB_RULE.REPEATED:
			if field.value.size() > 0:
				result += "[\n"
				nesting += 1
				for i in range(field.value.size()):
					result += tabulate(str(i) + ": ", nesting)
					result += value_to_string(field.value[i], field, nesting)
					if i != (field.value.size() - 1):
						result += ","
					result += "\n"
				nesting -= 1
				result += tabulate("]", nesting)
			else:
				result += "[]"
		else:
			result += value_to_string(field.value, field, nesting)
		result += ";\n"
		return result

	static func message_to_string(data, nesting : int = 0) -> String:
		var DEFAULT_VALUES
		if PROTO_VERSION == 2:
			DEFAULT_VALUES = DEFAULT_VALUES_2
		elif PROTO_VERSION == 3:
			DEFAULT_VALUES = DEFAULT_VALUES_3
		var result : String = ""
		var keys : Array = data.keys()
		keys.sort()
		for i in keys:
			if data[i].field.value != null:
				if data[i].state == PB_SERVICE_STATE.UNFILLED \
				&& !data[i].field.is_map_field \
				&& typeof(data[i].field.value) == typeof(DEFAULT_VALUES[data[i].field.type]) \
				&& data[i].field.value == DEFAULT_VALUES[data[i].field.type]:
					continue
				elif data[i].field.rule == PB_RULE.REPEATED && data[i].field.value.size() == 0:
					continue
				result += field_to_string(data[i].field, nesting)
			elif data[i].field.rule == PB_RULE.REQUIRED:
				result += data[i].field.name + ": " + "error"
		return result



############### USER DATA BEGIN ################


enum AssetType {
	AssetType_Record = 0,
	AssetType_Character = 1,
	AssetType_Scene = 2,
	AssetType_Item = 3,
	AssetType_Pet = 4,
	AssetType_NPC = 5,
	AssetType_Decoration = 6,
	AssetType_Building = 7,
	AssetType_Character_Skill = 8,
	AssetType_Pet_Skill = 9
}

enum AssetIDRange {
	AssetIDRange_Unknow = 0,
	AssetIDRange_Record_Start = 1,
	AssetIDRange_Record_End = 999999,
	AssetIDRange_Character_Start = 1000000,
	AssetIDRange_Character_End = 1999999,
	AssetIDRange_Scene_Start = 2000000,
	AssetIDRange_Scene_End = 2999999,
	AssetIDRange_Item_Start = 3000000,
	AssetIDRange_Item_End = 3999999,
	AssetIDRange_Pet_Start = 4000000,
	AssetIDRange_Pet_End = 4999999,
	AssetIDRange_NPC_Start = 5000000,
	AssetIDRange_NPC_End = 5999999,
	AssetIDRange_Decoration_Start = 6000000,
	AssetIDRange_Decoration_End = 6999999,
	AssetIDRange_Building_Start = 7000000,
	AssetIDRange_Building_End = 7999999,
	AssetIDRange_Character_Skill_Start = 8000000,
	AssetIDRange_Character_Skill_End = 8999999,
	AssetIDRange_Pet_Skill_Start = 9000000,
	AssetIDRange_Pet_Skill_End = 9999999
}

enum AssetIDRecord {
	AssetIDRecord_Unknow = 0,
	AssetIDRecord_AssetID = 1,
	AssetIDRecord_Direction = 10,
	AssetIDRecord_Action = 11
}

enum AssetElemental {
	AssetElemental_Unknow = 0,
	AssetElemental_Earth = 1,
	AssetElemental_Water = 2,
	AssetElemental_Fire = 3,
	AssetElemental_Wind = 4,
	AssetElemental_Max = 5
}

enum AssetDirection {
	AssetDirection_Unknow = 0,
	AssetDirection_Up = 1,
	AssetDirection_UpRight = 2,
	AssetDirection_Right = 3,
	AssetDirection_DownRight = 4,
	AssetDirection_Down = 5,
	AssetDirection_DownLeft = 6,
	AssetDirection_Left = 7,
	AssetDirection_UpLeft = 8,
	AssetDirection_Max = 9
}

enum CharacterAction {
	CharacterAction_Unknow = 0,
	CharacterAction_Attack = 1,
	CharacterAction_Wave = 2,
	CharacterAction_Faint = 3,
	CharacterAction_Hurt = 4,
	CharacterAction_Defense = 5,
	CharacterAction_Sad = 6,
	CharacterAction_Angry = 7,
	CharacterAction_Sit = 8,
	CharacterAction_Stand = 9,
	CharacterAction_Throw = 10,
	CharacterAction_Nod = 11,
	CharacterAction_Walk = 12,
	CharacterAction_Happy = 13,
	CharacterAction_Max = 14
}

class ElementalPoints:
	extends RefCounted
	func _init():
		var service

		__earth = PBField.new("earth", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __earth
		data[__earth.tag] = service

		__water = PBField.new("water", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __water
		data[__water.tag] = service

		__fire = PBField.new("fire", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __fire
		data[__fire.tag] = service

		__wind = PBField.new("wind", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __wind
		data[__wind.tag] = service

	var data = {}

	var __earth: PBField
	func has_earth() -> bool:
		if __earth.value != null:
			return true
		return false
	func get_earth() -> int:
		return __earth.value
	func clear_earth() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__earth.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_earth(value : int) -> void:
		__earth.value = value

	var __water: PBField
	func has_water() -> bool:
		if __water.value != null:
			return true
		return false
	func get_water() -> int:
		return __water.value
	func clear_water() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__water.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_water(value : int) -> void:
		__water.value = value

	var __fire: PBField
	func has_fire() -> bool:
		if __fire.value != null:
			return true
		return false
	func get_fire() -> int:
		return __fire.value
	func clear_fire() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__fire.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_fire(value : int) -> void:
		__fire.value = value

	var __wind: PBField
	func has_wind() -> bool:
		if __wind.value != null:
			return true
		return false
	func get_wind() -> int:
		return __wind.value
	func clear_wind() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__wind.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_wind(value : int) -> void:
		__wind.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterAttributePoints:
	extends RefCounted
	func _init():
		var service

		__vitality = PBField.new("vitality", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __vitality
		data[__vitality.tag] = service

		__strength = PBField.new("strength", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __strength
		data[__strength.tag] = service

		__toughness = PBField.new("toughness", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __toughness
		data[__toughness.tag] = service

		__dexterity = PBField.new("dexterity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __dexterity
		data[__dexterity.tag] = service

	var data = {}

	var __vitality: PBField
	func has_vitality() -> bool:
		if __vitality.value != null:
			return true
		return false
	func get_vitality() -> int:
		return __vitality.value
	func clear_vitality() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__vitality.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_vitality(value : int) -> void:
		__vitality.value = value

	var __strength: PBField
	func has_strength() -> bool:
		if __strength.value != null:
			return true
		return false
	func get_strength() -> int:
		return __strength.value
	func clear_strength() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__strength.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_strength(value : int) -> void:
		__strength.value = value

	var __toughness: PBField
	func has_toughness() -> bool:
		if __toughness.value != null:
			return true
		return false
	func get_toughness() -> int:
		return __toughness.value
	func clear_toughness() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__toughness.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_toughness(value : int) -> void:
		__toughness.value = value

	var __dexterity: PBField
	func has_dexterity() -> bool:
		if __dexterity.value != null:
			return true
		return false
	func get_dexterity() -> int:
		return __dexterity.value
	func clear_dexterity() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__dexterity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_dexterity(value : int) -> void:
		__dexterity.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

enum ElementalLimit {
	ElementalLimit_Unspecified = 0,
	ElementalLimit_MaxActiveTypeCount = 2,
	ElementalLimit_TotalPoint = 10
}

enum CharacterAttributeLimit {
	CharacterAttributeLimit_Unspecified = 0,
	CharacterAttributeLimit_TotalPoint = 20
}

class CharacterLuckState:
	extends RefCounted
	func _init():
		var service

		__base_luck = PBField.new("base_luck", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __base_luck
		data[__base_luck.tag] = service

		__last_refresh_timestamp_ms = PBField.new("last_refresh_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __last_refresh_timestamp_ms
		data[__last_refresh_timestamp_ms.tag] = service

	var data = {}

	var __base_luck: PBField
	func has_base_luck() -> bool:
		if __base_luck.value != null:
			return true
		return false
	func get_base_luck() -> int:
		return __base_luck.value
	func clear_base_luck() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__base_luck.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_base_luck(value : int) -> void:
		__base_luck.value = value

	var __last_refresh_timestamp_ms: PBField
	func has_last_refresh_timestamp_ms() -> bool:
		if __last_refresh_timestamp_ms.value != null:
			return true
		return false
	func get_last_refresh_timestamp_ms() -> int:
		return __last_refresh_timestamp_ms.value
	func clear_last_refresh_timestamp_ms() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__last_refresh_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_last_refresh_timestamp_ms(value : int) -> void:
		__last_refresh_timestamp_ms.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterRecord:
	extends RefCounted
	func _init():
		var service

		__uuid = PBField.new("uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __uuid
		data[__uuid.tag] = service

		__nick = PBField.new("nick", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __nick
		data[__nick.tag] = service

		__asset_id = PBField.new("asset_id", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __asset_id
		data[__asset_id.tag] = service

		__exp = PBField.new("exp", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __exp
		data[__exp.tag] = service

		__earth = PBField.new("earth", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __earth
		data[__earth.tag] = service

		__water = PBField.new("water", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __water
		data[__water.tag] = service

		__fire = PBField.new("fire", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __fire
		data[__fire.tag] = service

		__wind = PBField.new("wind", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __wind
		data[__wind.tag] = service

		__available_point = PBField.new("available_point", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 9, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __available_point
		data[__available_point.tag] = service

		__vitality = PBField.new("vitality", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __vitality
		data[__vitality.tag] = service

		__strength = PBField.new("strength", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __strength
		data[__strength.tag] = service

		__toughness = PBField.new("toughness", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __toughness
		data[__toughness.tag] = service

		__dexterity = PBField.new("dexterity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __dexterity
		data[__dexterity.tag] = service

		__last_login_timestamp_ms = PBField.new("last_login_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 14, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __last_login_timestamp_ms
		data[__last_login_timestamp_ms.tag] = service

		__last_logout_timestamp_ms = PBField.new("last_logout_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 15, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __last_logout_timestamp_ms
		data[__last_logout_timestamp_ms.tag] = service

		__create_timestamp_ms = PBField.new("create_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 16, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __create_timestamp_ms
		data[__create_timestamp_ms.tag] = service

		__rebirth_count = PBField.new("rebirth_count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 17, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __rebirth_count
		data[__rebirth_count.tag] = service

		__scene_id = PBField.new("scene_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 18, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __scene_id
		data[__scene_id.tag] = service

		__luck_state = PBField.new("luck_state", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 19, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __luck_state
		service.func_ref = Callable(self, "new_luck_state")
		data[__luck_state.tag] = service

		var __asset_id_record_map_default: Array = []
		__asset_id_record_map = PBField.new("asset_id_record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 20, true, __asset_id_record_map_default)
		service = PBServiceField.new()
		service.field = __asset_id_record_map
		service.func_ref = Callable(self, "add_empty_asset_id_record_map")
		data[__asset_id_record_map.tag] = service

		var __record_map_default: Array = []
		__record_map = PBField.new("record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 1000, true, __record_map_default)
		service = PBServiceField.new()
		service.field = __record_map
		service.func_ref = Callable(self, "add_empty_record_map")
		data[__record_map.tag] = service

		var __pet_record_list_default: Array[PetRecord] = []
		__pet_record_list = PBField.new("pet_record_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2000, true, __pet_record_list_default)
		service = PBServiceField.new()
		service.field = __pet_record_list
		service.func_ref = Callable(self, "add_pet_record_list")
		data[__pet_record_list.tag] = service

	var data = {}

	var __uuid: PBField
	func has_uuid() -> bool:
		if __uuid.value != null:
			return true
		return false
	func get_uuid() -> int:
		return __uuid.value
	func clear_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_uuid(value : int) -> void:
		__uuid.value = value

	var __nick: PBField
	func has_nick() -> bool:
		if __nick.value != null:
			return true
		return false
	func get_nick() -> String:
		return __nick.value
	func clear_nick() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__nick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_nick(value : String) -> void:
		__nick.value = value

	var __asset_id: PBField
	func has_asset_id() -> bool:
		if __asset_id.value != null:
			return true
		return false
	func get_asset_id() -> int:
		return __asset_id.value
	func clear_asset_id() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__asset_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_asset_id(value : int) -> void:
		__asset_id.value = value

	var __exp: PBField
	func has_exp() -> bool:
		if __exp.value != null:
			return true
		return false
	func get_exp() -> int:
		return __exp.value
	func clear_exp() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__exp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_exp(value : int) -> void:
		__exp.value = value

	var __earth: PBField
	func has_earth() -> bool:
		if __earth.value != null:
			return true
		return false
	func get_earth() -> int:
		return __earth.value
	func clear_earth() -> void:
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__earth.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_earth(value : int) -> void:
		__earth.value = value

	var __water: PBField
	func has_water() -> bool:
		if __water.value != null:
			return true
		return false
	func get_water() -> int:
		return __water.value
	func clear_water() -> void:
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__water.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_water(value : int) -> void:
		__water.value = value

	var __fire: PBField
	func has_fire() -> bool:
		if __fire.value != null:
			return true
		return false
	func get_fire() -> int:
		return __fire.value
	func clear_fire() -> void:
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__fire.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_fire(value : int) -> void:
		__fire.value = value

	var __wind: PBField
	func has_wind() -> bool:
		if __wind.value != null:
			return true
		return false
	func get_wind() -> int:
		return __wind.value
	func clear_wind() -> void:
		data[8].state = PB_SERVICE_STATE.UNFILLED
		__wind.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_wind(value : int) -> void:
		__wind.value = value

	var __available_point: PBField
	func has_available_point() -> bool:
		if __available_point.value != null:
			return true
		return false
	func get_available_point() -> int:
		return __available_point.value
	func clear_available_point() -> void:
		data[9].state = PB_SERVICE_STATE.UNFILLED
		__available_point.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_available_point(value : int) -> void:
		__available_point.value = value

	var __vitality: PBField
	func has_vitality() -> bool:
		if __vitality.value != null:
			return true
		return false
	func get_vitality() -> int:
		return __vitality.value
	func clear_vitality() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__vitality.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_vitality(value : int) -> void:
		__vitality.value = value

	var __strength: PBField
	func has_strength() -> bool:
		if __strength.value != null:
			return true
		return false
	func get_strength() -> int:
		return __strength.value
	func clear_strength() -> void:
		data[11].state = PB_SERVICE_STATE.UNFILLED
		__strength.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_strength(value : int) -> void:
		__strength.value = value

	var __toughness: PBField
	func has_toughness() -> bool:
		if __toughness.value != null:
			return true
		return false
	func get_toughness() -> int:
		return __toughness.value
	func clear_toughness() -> void:
		data[12].state = PB_SERVICE_STATE.UNFILLED
		__toughness.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_toughness(value : int) -> void:
		__toughness.value = value

	var __dexterity: PBField
	func has_dexterity() -> bool:
		if __dexterity.value != null:
			return true
		return false
	func get_dexterity() -> int:
		return __dexterity.value
	func clear_dexterity() -> void:
		data[13].state = PB_SERVICE_STATE.UNFILLED
		__dexterity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_dexterity(value : int) -> void:
		__dexterity.value = value

	var __last_login_timestamp_ms: PBField
	func has_last_login_timestamp_ms() -> bool:
		if __last_login_timestamp_ms.value != null:
			return true
		return false
	func get_last_login_timestamp_ms() -> int:
		return __last_login_timestamp_ms.value
	func clear_last_login_timestamp_ms() -> void:
		data[14].state = PB_SERVICE_STATE.UNFILLED
		__last_login_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_last_login_timestamp_ms(value : int) -> void:
		__last_login_timestamp_ms.value = value

	var __last_logout_timestamp_ms: PBField
	func has_last_logout_timestamp_ms() -> bool:
		if __last_logout_timestamp_ms.value != null:
			return true
		return false
	func get_last_logout_timestamp_ms() -> int:
		return __last_logout_timestamp_ms.value
	func clear_last_logout_timestamp_ms() -> void:
		data[15].state = PB_SERVICE_STATE.UNFILLED
		__last_logout_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_last_logout_timestamp_ms(value : int) -> void:
		__last_logout_timestamp_ms.value = value

	var __create_timestamp_ms: PBField
	func has_create_timestamp_ms() -> bool:
		if __create_timestamp_ms.value != null:
			return true
		return false
	func get_create_timestamp_ms() -> int:
		return __create_timestamp_ms.value
	func clear_create_timestamp_ms() -> void:
		data[16].state = PB_SERVICE_STATE.UNFILLED
		__create_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_create_timestamp_ms(value : int) -> void:
		__create_timestamp_ms.value = value

	var __rebirth_count: PBField
	func has_rebirth_count() -> bool:
		if __rebirth_count.value != null:
			return true
		return false
	func get_rebirth_count() -> int:
		return __rebirth_count.value
	func clear_rebirth_count() -> void:
		data[17].state = PB_SERVICE_STATE.UNFILLED
		__rebirth_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_rebirth_count(value : int) -> void:
		__rebirth_count.value = value

	var __scene_id: PBField
	func has_scene_id() -> bool:
		if __scene_id.value != null:
			return true
		return false
	func get_scene_id() -> int:
		return __scene_id.value
	func clear_scene_id() -> void:
		data[18].state = PB_SERVICE_STATE.UNFILLED
		__scene_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_scene_id(value : int) -> void:
		__scene_id.value = value

	var __luck_state: PBField
	func has_luck_state() -> bool:
		if __luck_state.value != null:
			return true
		return false
	func get_luck_state() -> CharacterLuckState:
		return __luck_state.value
	func clear_luck_state() -> void:
		data[19].state = PB_SERVICE_STATE.UNFILLED
		__luck_state.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_luck_state() -> CharacterLuckState:
		__luck_state.value = CharacterLuckState.new()
		return __luck_state.value

	var __asset_id_record_map: PBField
	func get_raw_asset_id_record_map():
		return __asset_id_record_map.value
	func get_asset_id_record_map():
		return PBPacker.construct_map(__asset_id_record_map.value)
	func clear_asset_id_record_map():
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__asset_id_record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_asset_id_record_map() -> CharacterRecord.map_type_asset_id_record_map:
		var element = CharacterRecord.map_type_asset_id_record_map.new()
		__asset_id_record_map.value.append(element)
		return element
	func add_asset_id_record_map(a_key, a_value) -> void:
		var idx = -1
		for i in range(__asset_id_record_map.value.size()):
			if __asset_id_record_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = CharacterRecord.map_type_asset_id_record_map.new()
		element.set_key(a_key)
		element.set_value(a_value)
		if idx != -1:
			__asset_id_record_map.value[idx] = element
		else:
			__asset_id_record_map.value.append(element)

	var __record_map: PBField
	func get_raw_record_map():
		return __record_map.value
	func get_record_map():
		return PBPacker.construct_map(__record_map.value)
	func clear_record_map():
		data[1000].state = PB_SERVICE_STATE.UNFILLED
		__record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_record_map() -> CharacterRecord.map_type_record_map:
		var element = CharacterRecord.map_type_record_map.new()
		__record_map.value.append(element)
		return element
	func add_record_map(a_key) -> RecordPrimary:
		var idx = -1
		for i in range(__record_map.value.size()):
			if __record_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = CharacterRecord.map_type_record_map.new()
		element.set_key(a_key)
		if idx != -1:
			__record_map.value[idx] = element
		else:
			__record_map.value.append(element)
		return element.new_value()

	var __pet_record_list: PBField
	func get_pet_record_list() -> Array[PetRecord]:
		return __pet_record_list.value
	func clear_pet_record_list() -> void:
		data[2000].state = PB_SERVICE_STATE.UNFILLED
		__pet_record_list.value.clear()
	func add_pet_record_list() -> PetRecord:
		var element = PetRecord.new()
		__pet_record_list.value.append(element)
		return element

	class map_type_asset_id_record_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> int:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_value(value : int) -> void:
			__value.value = value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	class map_type_record_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			service.func_ref = Callable(self, "new_value")
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> RecordPrimary:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		func new_value() -> RecordPrimary:
			__value.value = RecordPrimary.new()
			return __value.value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class RecordPrimary:
	extends RefCounted
	func _init():
		var service

		__primary_id = PBField.new("primary_id", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __primary_id
		data[__primary_id.tag] = service

		var __secondary_record_map_default: Array = []
		__secondary_record_map = PBField.new("secondary_record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 2, true, __secondary_record_map_default)
		service = PBServiceField.new()
		service.field = __secondary_record_map
		service.func_ref = Callable(self, "add_empty_secondary_record_map")
		data[__secondary_record_map.tag] = service

	var data = {}

	var __primary_id: PBField
	func has_primary_id() -> bool:
		if __primary_id.value != null:
			return true
		return false
	func get_primary_id() -> int:
		return __primary_id.value
	func clear_primary_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__primary_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_primary_id(value : int) -> void:
		__primary_id.value = value

	var __secondary_record_map: PBField
	func get_raw_secondary_record_map():
		return __secondary_record_map.value
	func get_secondary_record_map():
		return PBPacker.construct_map(__secondary_record_map.value)
	func clear_secondary_record_map():
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__secondary_record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_secondary_record_map() -> RecordPrimary.map_type_secondary_record_map:
		var element = RecordPrimary.map_type_secondary_record_map.new()
		__secondary_record_map.value.append(element)
		return element
	func add_secondary_record_map(a_key) -> RecordSecondary:
		var idx = -1
		for i in range(__secondary_record_map.value.size()):
			if __secondary_record_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = RecordPrimary.map_type_secondary_record_map.new()
		element.set_key(a_key)
		if idx != -1:
			__secondary_record_map.value[idx] = element
		else:
			__secondary_record_map.value.append(element)
		return element.new_value()

	class map_type_secondary_record_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			service.func_ref = Callable(self, "new_value")
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> RecordSecondary:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		func new_value() -> RecordSecondary:
			__value.value = RecordSecondary.new()
			return __value.value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class RecordSecondary:
	extends RefCounted
	func _init():
		var service

		__secondary_id = PBField.new("secondary_id", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __secondary_id
		data[__secondary_id.tag] = service

		__timestamp_ms = PBField.new("timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __timestamp_ms
		data[__timestamp_ms.tag] = service

		var __data_default: Array[int] = []
		__data = PBField.new("data", PB_DATA_TYPE.UINT64, PB_RULE.REPEATED, 3, true, __data_default)
		service = PBServiceField.new()
		service.field = __data
		data[__data.tag] = service

		var __str_data_default: Array[String] = []
		__str_data = PBField.new("str_data", PB_DATA_TYPE.STRING, PB_RULE.REPEATED, 4, true, __str_data_default)
		service = PBServiceField.new()
		service.field = __str_data
		data[__str_data.tag] = service

	var data = {}

	var __secondary_id: PBField
	func has_secondary_id() -> bool:
		if __secondary_id.value != null:
			return true
		return false
	func get_secondary_id() -> int:
		return __secondary_id.value
	func clear_secondary_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__secondary_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_secondary_id(value : int) -> void:
		__secondary_id.value = value

	var __timestamp_ms: PBField
	func has_timestamp_ms() -> bool:
		if __timestamp_ms.value != null:
			return true
		return false
	func get_timestamp_ms() -> int:
		return __timestamp_ms.value
	func clear_timestamp_ms() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_timestamp_ms(value : int) -> void:
		__timestamp_ms.value = value

	var __data: PBField
	func get_data() -> Array[int]:
		return __data.value
	func clear_data() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__data.value.clear()
	func add_data(value : int) -> void:
		__data.value.append(value)

	var __str_data: PBField
	func get_str_data() -> Array[String]:
		return __str_data.value
	func clear_str_data() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__str_data.value.clear()
	func add_str_data(value : String) -> void:
		__str_data.value.append(value)

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

enum PetAction {
	PetAction_Unknow = 0,
	PetAction_Attack = 1,
	PetAction_Faint = 2,
	PetAction_Hurt = 3,
	PetAction_Defense = 4,
	PetAction_Stand = 5,
	PetAction_Walk = 6,
	PetAction_AttackShort = 7,
	PetAction_Max = 8
}

enum PetRarity {
	PetRarity_Unknow = 0,
	PetRarity_Common = 1,
	PetRarity_Rare = 2,
	PetRarity_Epic = 3,
	PetRarity_Legendary = 4,
	PetRarity_Mythic = 5,
	PetRarity_Max = 6
}

enum PetGrade {
	PetGrade_Unknow = 0,
	PetGrade_Common = 1,
	PetGrade_Rare = 2,
	PetGrade_Epic = 3,
	PetGrade_Legendary = 4,
	PetGrade_Mythic = 5,
	PetGrade_Max = 6
}

enum PetRecordLimit {
	PetRecordLimit_Unspecified = 0,
	PetRecordLimit_MaxCarryCount = 5
}

enum PetCarryStatus {
	PetCarryStatus_Unknow = 0,
	PetCarryStatus_Rest = 1,
	PetCarryStatus_Battle = 2,
	PetCarryStatus_Wait = 3,
	PetCarryStatus_Mount = 4,
	PetCarryStatus_Max = 5
}

class PetRecord:
	extends RefCounted
	func _init():
		var service

		__uuid = PBField.new("uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __uuid
		data[__uuid.tag] = service

		__nick = PBField.new("nick", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __nick
		data[__nick.tag] = service

		__carry_status = PBField.new("carry_status", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __carry_status
		data[__carry_status.tag] = service

		__grade = PBField.new("grade", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __grade
		data[__grade.tag] = service

		__exp = PBField.new("exp", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __exp
		data[__exp.tag] = service

		__loyalty = PBField.new("loyalty", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __loyalty
		data[__loyalty.tag] = service

		__saved_base_vitality = PBField.new("saved_base_vitality", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __saved_base_vitality
		data[__saved_base_vitality.tag] = service

		__saved_base_strength = PBField.new("saved_base_strength", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __saved_base_strength
		data[__saved_base_strength.tag] = service

		__saved_base_toughness = PBField.new("saved_base_toughness", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 9, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __saved_base_toughness
		data[__saved_base_toughness.tag] = service

		__saved_base_dexterity = PBField.new("saved_base_dexterity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __saved_base_dexterity
		data[__saved_base_dexterity.tag] = service

		__raw_vitality = PBField.new("raw_vitality", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __raw_vitality
		data[__raw_vitality.tag] = service

		__raw_strength = PBField.new("raw_strength", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __raw_strength
		data[__raw_strength.tag] = service

		__raw_toughness = PBField.new("raw_toughness", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __raw_toughness
		data[__raw_toughness.tag] = service

		__raw_dexterity = PBField.new("raw_dexterity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 14, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __raw_dexterity
		data[__raw_dexterity.tag] = service

		__create_timestamp_ms = PBField.new("create_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 15, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __create_timestamp_ms
		data[__create_timestamp_ms.tag] = service

		__rebirth_count = PBField.new("rebirth_count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 16, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __rebirth_count
		data[__rebirth_count.tag] = service

		__asset_id = PBField.new("asset_id", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 17, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __asset_id
		data[__asset_id.tag] = service

		var __asset_record_base_map_default: Array = []
		__asset_record_base_map = PBField.new("asset_record_base_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 20, true, __asset_record_base_map_default)
		service = PBServiceField.new()
		service.field = __asset_record_base_map
		service.func_ref = Callable(self, "add_empty_asset_record_base_map")
		data[__asset_record_base_map.tag] = service

		var __record_map_default: Array = []
		__record_map = PBField.new("record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 1000, true, __record_map_default)
		service = PBServiceField.new()
		service.field = __record_map
		service.func_ref = Callable(self, "add_empty_record_map")
		data[__record_map.tag] = service

	var data = {}

	var __uuid: PBField
	func has_uuid() -> bool:
		if __uuid.value != null:
			return true
		return false
	func get_uuid() -> int:
		return __uuid.value
	func clear_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_uuid(value : int) -> void:
		__uuid.value = value

	var __nick: PBField
	func has_nick() -> bool:
		if __nick.value != null:
			return true
		return false
	func get_nick() -> String:
		return __nick.value
	func clear_nick() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__nick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_nick(value : String) -> void:
		__nick.value = value

	var __carry_status: PBField
	func has_carry_status() -> bool:
		if __carry_status.value != null:
			return true
		return false
	func get_carry_status():
		return __carry_status.value
	func clear_carry_status() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__carry_status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_carry_status(value) -> void:
		__carry_status.value = value

	var __grade: PBField
	func has_grade() -> bool:
		if __grade.value != null:
			return true
		return false
	func get_grade():
		return __grade.value
	func clear_grade() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__grade.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_grade(value) -> void:
		__grade.value = value

	var __exp: PBField
	func has_exp() -> bool:
		if __exp.value != null:
			return true
		return false
	func get_exp() -> int:
		return __exp.value
	func clear_exp() -> void:
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__exp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_exp(value : int) -> void:
		__exp.value = value

	var __loyalty: PBField
	func has_loyalty() -> bool:
		if __loyalty.value != null:
			return true
		return false
	func get_loyalty() -> int:
		return __loyalty.value
	func clear_loyalty() -> void:
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__loyalty.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_loyalty(value : int) -> void:
		__loyalty.value = value

	var __saved_base_vitality: PBField
	func has_saved_base_vitality() -> bool:
		if __saved_base_vitality.value != null:
			return true
		return false
	func get_saved_base_vitality() -> int:
		return __saved_base_vitality.value
	func clear_saved_base_vitality() -> void:
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__saved_base_vitality.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_saved_base_vitality(value : int) -> void:
		__saved_base_vitality.value = value

	var __saved_base_strength: PBField
	func has_saved_base_strength() -> bool:
		if __saved_base_strength.value != null:
			return true
		return false
	func get_saved_base_strength() -> int:
		return __saved_base_strength.value
	func clear_saved_base_strength() -> void:
		data[8].state = PB_SERVICE_STATE.UNFILLED
		__saved_base_strength.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_saved_base_strength(value : int) -> void:
		__saved_base_strength.value = value

	var __saved_base_toughness: PBField
	func has_saved_base_toughness() -> bool:
		if __saved_base_toughness.value != null:
			return true
		return false
	func get_saved_base_toughness() -> int:
		return __saved_base_toughness.value
	func clear_saved_base_toughness() -> void:
		data[9].state = PB_SERVICE_STATE.UNFILLED
		__saved_base_toughness.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_saved_base_toughness(value : int) -> void:
		__saved_base_toughness.value = value

	var __saved_base_dexterity: PBField
	func has_saved_base_dexterity() -> bool:
		if __saved_base_dexterity.value != null:
			return true
		return false
	func get_saved_base_dexterity() -> int:
		return __saved_base_dexterity.value
	func clear_saved_base_dexterity() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__saved_base_dexterity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_saved_base_dexterity(value : int) -> void:
		__saved_base_dexterity.value = value

	var __raw_vitality: PBField
	func has_raw_vitality() -> bool:
		if __raw_vitality.value != null:
			return true
		return false
	func get_raw_vitality() -> int:
		return __raw_vitality.value
	func clear_raw_vitality() -> void:
		data[11].state = PB_SERVICE_STATE.UNFILLED
		__raw_vitality.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_raw_vitality(value : int) -> void:
		__raw_vitality.value = value

	var __raw_strength: PBField
	func has_raw_strength() -> bool:
		if __raw_strength.value != null:
			return true
		return false
	func get_raw_strength() -> int:
		return __raw_strength.value
	func clear_raw_strength() -> void:
		data[12].state = PB_SERVICE_STATE.UNFILLED
		__raw_strength.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_raw_strength(value : int) -> void:
		__raw_strength.value = value

	var __raw_toughness: PBField
	func has_raw_toughness() -> bool:
		if __raw_toughness.value != null:
			return true
		return false
	func get_raw_toughness() -> int:
		return __raw_toughness.value
	func clear_raw_toughness() -> void:
		data[13].state = PB_SERVICE_STATE.UNFILLED
		__raw_toughness.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_raw_toughness(value : int) -> void:
		__raw_toughness.value = value

	var __raw_dexterity: PBField
	func has_raw_dexterity() -> bool:
		if __raw_dexterity.value != null:
			return true
		return false
	func get_raw_dexterity() -> int:
		return __raw_dexterity.value
	func clear_raw_dexterity() -> void:
		data[14].state = PB_SERVICE_STATE.UNFILLED
		__raw_dexterity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_raw_dexterity(value : int) -> void:
		__raw_dexterity.value = value

	var __create_timestamp_ms: PBField
	func has_create_timestamp_ms() -> bool:
		if __create_timestamp_ms.value != null:
			return true
		return false
	func get_create_timestamp_ms() -> int:
		return __create_timestamp_ms.value
	func clear_create_timestamp_ms() -> void:
		data[15].state = PB_SERVICE_STATE.UNFILLED
		__create_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_create_timestamp_ms(value : int) -> void:
		__create_timestamp_ms.value = value

	var __rebirth_count: PBField
	func has_rebirth_count() -> bool:
		if __rebirth_count.value != null:
			return true
		return false
	func get_rebirth_count() -> int:
		return __rebirth_count.value
	func clear_rebirth_count() -> void:
		data[16].state = PB_SERVICE_STATE.UNFILLED
		__rebirth_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_rebirth_count(value : int) -> void:
		__rebirth_count.value = value

	var __asset_id: PBField
	func has_asset_id() -> bool:
		if __asset_id.value != null:
			return true
		return false
	func get_asset_id() -> int:
		return __asset_id.value
	func clear_asset_id() -> void:
		data[17].state = PB_SERVICE_STATE.UNFILLED
		__asset_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_asset_id(value : int) -> void:
		__asset_id.value = value

	var __asset_record_base_map: PBField
	func get_raw_asset_record_base_map():
		return __asset_record_base_map.value
	func get_asset_record_base_map():
		return PBPacker.construct_map(__asset_record_base_map.value)
	func clear_asset_record_base_map():
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__asset_record_base_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_asset_record_base_map() -> PetRecord.map_type_asset_record_base_map:
		var element = PetRecord.map_type_asset_record_base_map.new()
		__asset_record_base_map.value.append(element)
		return element
	func add_asset_record_base_map(a_key, a_value) -> void:
		var idx = -1
		for i in range(__asset_record_base_map.value.size()):
			if __asset_record_base_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = PetRecord.map_type_asset_record_base_map.new()
		element.set_key(a_key)
		element.set_value(a_value)
		if idx != -1:
			__asset_record_base_map.value[idx] = element
		else:
			__asset_record_base_map.value.append(element)

	var __record_map: PBField
	func get_raw_record_map():
		return __record_map.value
	func get_record_map():
		return PBPacker.construct_map(__record_map.value)
	func clear_record_map():
		data[1000].state = PB_SERVICE_STATE.UNFILLED
		__record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_record_map() -> PetRecord.map_type_record_map:
		var element = PetRecord.map_type_record_map.new()
		__record_map.value.append(element)
		return element
	func add_record_map(a_key) -> RecordPrimary:
		var idx = -1
		for i in range(__record_map.value.size()):
			if __record_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = PetRecord.map_type_record_map.new()
		element.set_key(a_key)
		if idx != -1:
			__record_map.value[idx] = element
		else:
			__record_map.value.append(element)
		return element.new_value()

	class map_type_asset_record_base_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> int:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_value(value : int) -> void:
			__value.value = value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	class map_type_record_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			service.func_ref = Callable(self, "new_value")
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> RecordPrimary:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		func new_value() -> RecordPrimary:
			__value.value = RecordPrimary.new()
			return __value.value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

enum CombatEnemyGroupEnemyCountRange {
	CombatEnemyGroupEnemyCountRange_Unknow = 0,
	CombatEnemyGroupEnemyCountRange_Min = 1,
	CombatEnemyGroupEnemyCountRange_Max = 10
}

enum CombatEnemyGroupBabyRate {
	CombatEnemyGroupBabyRate_Min = 0,
	CombatEnemyGroupBabyRate_Max = 100000
}

enum CombatCamp {
	CombatCamp_Initiator = 0,
	CombatCamp_Defender = 1
}

enum CombatCampPosition {
	CombatCampPosition_Unknow = 0,
	CombatCampPosition_Count = 10
}

enum CombatEventKind {
	CombatEventKind_Unknown = 0,
	CombatEventKind_Action = 1,
	CombatEventKind_Counter = 2,
	CombatEventKind_Combo = 3,
	CombatEventKind_Status = 4,
	CombatEventKind_Escape = 5
}

enum CombatEffectKind {
	CombatEffectKind_Unknown = 0,
	CombatEffectKind_Damage = 1,
	CombatEffectKind_Heal = 2,
	CombatEffectKind_Guard = 3,
	CombatEffectKind_Miss = 4,
	CombatEffectKind_Status = 5,
	CombatEffectKind_UnitAlive = 6,
	CombatEffectKind_Text = 7,
	CombatEffectKind_Dodge = 8,
	CombatEffectKind_Motion = 9,
	CombatEffectKind_Knockdown = 10,
	CombatEffectKind_Knockback = 11,
	CombatEffectKind_Escape = 12
}

enum CombatHitResult {
	CombatHitResult_Unknown = 0,
	CombatHitResult_Normal = 1,
	CombatHitResult_Critical = 2,
	CombatHitResult_Miss = 3,
	CombatHitResult_Dodge = 4,
	CombatHitResult_Guard = 5,
	CombatHitResult_Death = 6,
	CombatHitResult_Counter = 7,
	CombatHitResult_Combo = 8,
	CombatHitResult_Knockdown = 9,
	CombatHitResult_Knockback = 10
}

enum CombatMotionType {
	CombatMotionType_Unknown = 0,
	CombatMotionType_Approach = 1,
	CombatMotionType_ReturnHome = 2
}

enum CombatKnockbackType {
	CombatKnockbackType_Unknown = 0,
	CombatKnockbackType_AccumulatedOverkill = 1,
	CombatKnockbackType_SingleHitOverkill = 2
}

enum CombatAssetType {
	CombatAssetType_Unknown = 0,
	CombatAssetType_HP = 1,
	CombatAssetType_MP = 2,
	CombatAssetType_Rage = 3
}

enum CombatStatusDeltaType {
	CombatStatusDeltaType_Unknown = 0,
	CombatStatusDeltaType_Add = 1,
	CombatStatusDeltaType_Remove = 2,
	CombatStatusDeltaType_Update = 3
}

enum CombatBattleEndReason {
	CombatBattleEndReason_Unknown = 0,
	CombatBattleEndReason_InitiatorWin = 1,
	CombatBattleEndReason_DefenderWin = 2,
	CombatBattleEndReason_Escape = 4
}

class CombatUnitKey:
	extends RefCounted
	func _init():
		var service

		__aid = PBField.new("aid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __aid
		data[__aid.tag] = service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

		__pet_uuid = PBField.new("pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __pet_uuid
		data[__pet_uuid.tag] = service

	var data = {}

	var __aid: PBField
	func has_aid() -> bool:
		if __aid.value != null:
			return true
		return false
	func get_aid() -> int:
		return __aid.value
	func clear_aid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__aid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_aid(value : int) -> void:
		__aid.value = value

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	var __pet_uuid: PBField
	func has_pet_uuid() -> bool:
		if __pet_uuid.value != null:
			return true
		return false
	func get_pet_uuid() -> int:
		return __pet_uuid.value
	func clear_pet_uuid() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_pet_uuid(value : int) -> void:
		__pet_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatLuckSnapshot:
	extends RefCounted
	func _init():
		var service

		__base_luck = PBField.new("base_luck", PB_DATA_TYPE.SINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32])
		service = PBServiceField.new()
		service.field = __base_luck
		data[__base_luck.tag] = service

		__equipment_modifier = PBField.new("equipment_modifier", PB_DATA_TYPE.SINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32])
		service = PBServiceField.new()
		service.field = __equipment_modifier
		data[__equipment_modifier.tag] = service

		__effective_luck = PBField.new("effective_luck", PB_DATA_TYPE.SINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32])
		service = PBServiceField.new()
		service.field = __effective_luck
		data[__effective_luck.tag] = service

	var data = {}

	var __base_luck: PBField
	func has_base_luck() -> bool:
		if __base_luck.value != null:
			return true
		return false
	func get_base_luck() -> int:
		return __base_luck.value
	func clear_base_luck() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__base_luck.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32]
	func set_base_luck(value : int) -> void:
		__base_luck.value = value

	var __equipment_modifier: PBField
	func has_equipment_modifier() -> bool:
		if __equipment_modifier.value != null:
			return true
		return false
	func get_equipment_modifier() -> int:
		return __equipment_modifier.value
	func clear_equipment_modifier() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__equipment_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32]
	func set_equipment_modifier(value : int) -> void:
		__equipment_modifier.value = value

	var __effective_luck: PBField
	func has_effective_luck() -> bool:
		if __effective_luck.value != null:
			return true
		return false
	func get_effective_luck() -> int:
		return __effective_luck.value
	func clear_effective_luck() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__effective_luck.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32]
	func set_effective_luck(value : int) -> void:
		__effective_luck.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatUnitAttribute:
	extends RefCounted
	func _init():
		var service

		__hp = PBField.new("hp", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __hp
		data[__hp.tag] = service

		__attack = PBField.new("attack", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __attack
		data[__attack.tag] = service

		__defense = PBField.new("defense", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __defense
		data[__defense.tag] = service

		__agility = PBField.new("agility", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __agility
		data[__agility.tag] = service

		__loyalty = PBField.new("loyalty", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __loyalty
		data[__loyalty.tag] = service

		__elemental = PBField.new("elemental", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __elemental
		service.func_ref = Callable(self, "new_elemental")
		data[__elemental.tag] = service

		__level = PBField.new("level", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __level
		data[__level.tag] = service

		__luck = PBField.new("luck", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 15, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __luck
		service.func_ref = Callable(self, "new_luck")
		data[__luck.tag] = service

	var data = {}

	var __hp: PBField
	func has_hp() -> bool:
		if __hp.value != null:
			return true
		return false
	func get_hp() -> int:
		return __hp.value
	func clear_hp() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__hp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_hp(value : int) -> void:
		__hp.value = value

	var __attack: PBField
	func has_attack() -> bool:
		if __attack.value != null:
			return true
		return false
	func get_attack() -> int:
		return __attack.value
	func clear_attack() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_attack(value : int) -> void:
		__attack.value = value

	var __defense: PBField
	func has_defense() -> bool:
		if __defense.value != null:
			return true
		return false
	func get_defense() -> int:
		return __defense.value
	func clear_defense() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_defense(value : int) -> void:
		__defense.value = value

	var __agility: PBField
	func has_agility() -> bool:
		if __agility.value != null:
			return true
		return false
	func get_agility() -> int:
		return __agility.value
	func clear_agility() -> void:
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__agility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_agility(value : int) -> void:
		__agility.value = value

	var __loyalty: PBField
	func has_loyalty() -> bool:
		if __loyalty.value != null:
			return true
		return false
	func get_loyalty() -> int:
		return __loyalty.value
	func clear_loyalty() -> void:
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__loyalty.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_loyalty(value : int) -> void:
		__loyalty.value = value

	var __elemental: PBField
	func has_elemental() -> bool:
		if __elemental.value != null:
			return true
		return false
	func get_elemental() -> ElementalPoints:
		return __elemental.value
	func clear_elemental() -> void:
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__elemental.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_elemental() -> ElementalPoints:
		__elemental.value = ElementalPoints.new()
		return __elemental.value

	var __level: PBField
	func has_level() -> bool:
		if __level.value != null:
			return true
		return false
	func get_level() -> int:
		return __level.value
	func clear_level() -> void:
		data[8].state = PB_SERVICE_STATE.UNFILLED
		__level.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_level(value : int) -> void:
		__level.value = value

	var __luck: PBField
	func has_luck() -> bool:
		if __luck.value != null:
			return true
		return false
	func get_luck() -> CombatLuckSnapshot:
		return __luck.value
	func clear_luck() -> void:
		data[15].state = PB_SERVICE_STATE.UNFILLED
		__luck.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_luck() -> CombatLuckSnapshot:
		__luck.value = CombatLuckSnapshot.new()
		return __luck.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatEquipmentBind:
	extends RefCounted
	func _init():
		var service

		__equipment_id = PBField.new("equipment_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __equipment_id
		data[__equipment_id.tag] = service

	var data = {}

	var __equipment_id: PBField
	func has_equipment_id() -> bool:
		if __equipment_id.value != null:
			return true
		return false
	func get_equipment_id() -> int:
		return __equipment_id.value
	func clear_equipment_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__equipment_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_equipment_id(value : int) -> void:
		__equipment_id.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatUnit:
	extends RefCounted
	func _init():
		var service

		__camp = PBField.new("camp", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __camp
		data[__camp.tag] = service

		__position = PBField.new("position", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __position
		data[__position.tag] = service

		__key = PBField.new("key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __key
		service.func_ref = Callable(self, "new_key")
		data[__key.tag] = service

		__character_id = PBField.new("character_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __character_id
		data[__character_id.tag] = service

		__pet_id = PBField.new("pet_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __pet_id
		data[__pet_id.tag] = service

		__mount_pet_id = PBField.new("mount_pet_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __mount_pet_id
		data[__mount_pet_id.tag] = service

		__attribute = PBField.new("attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 20, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __attribute
		service.func_ref = Callable(self, "new_attribute")
		data[__attribute.tag] = service

		var __equipment_list_default: Array[CombatEquipmentBind] = []
		__equipment_list = PBField.new("equipment_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 30, true, __equipment_list_default)
		service = PBServiceField.new()
		service.field = __equipment_list
		service.func_ref = Callable(self, "add_equipment_list")
		data[__equipment_list.tag] = service

	var data = {}

	var __camp: PBField
	func has_camp() -> bool:
		if __camp.value != null:
			return true
		return false
	func get_camp():
		return __camp.value
	func clear_camp() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__camp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_camp(value) -> void:
		__camp.value = value

	var __position: PBField
	func has_position() -> bool:
		if __position.value != null:
			return true
		return false
	func get_position() -> int:
		return __position.value
	func clear_position() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_position(value : int) -> void:
		__position.value = value

	var __key: PBField
	func has_key() -> bool:
		if __key.value != null:
			return true
		return false
	func get_key() -> CombatUnitKey:
		return __key.value
	func clear_key() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_key() -> CombatUnitKey:
		__key.value = CombatUnitKey.new()
		return __key.value

	var __character_id: PBField
	func has_character_id() -> bool:
		if __character_id.value != null:
			return true
		return false
	func get_character_id() -> int:
		return __character_id.value
	func clear_character_id() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__character_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_character_id(value : int) -> void:
		__character_id.value = value

	var __pet_id: PBField
	func has_pet_id() -> bool:
		if __pet_id.value != null:
			return true
		return false
	func get_pet_id() -> int:
		return __pet_id.value
	func clear_pet_id() -> void:
		data[11].state = PB_SERVICE_STATE.UNFILLED
		__pet_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_pet_id(value : int) -> void:
		__pet_id.value = value

	var __mount_pet_id: PBField
	func has_mount_pet_id() -> bool:
		if __mount_pet_id.value != null:
			return true
		return false
	func get_mount_pet_id() -> int:
		return __mount_pet_id.value
	func clear_mount_pet_id() -> void:
		data[13].state = PB_SERVICE_STATE.UNFILLED
		__mount_pet_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_mount_pet_id(value : int) -> void:
		__mount_pet_id.value = value

	var __attribute: PBField
	func has_attribute() -> bool:
		if __attribute.value != null:
			return true
		return false
	func get_attribute() -> CombatUnitAttribute:
		return __attribute.value
	func clear_attribute() -> void:
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_attribute() -> CombatUnitAttribute:
		__attribute.value = CombatUnitAttribute.new()
		return __attribute.value

	var __equipment_list: PBField
	func get_equipment_list() -> Array[CombatEquipmentBind]:
		return __equipment_list.value
	func clear_equipment_list() -> void:
		data[30].state = PB_SERVICE_STATE.UNFILLED
		__equipment_list.value.clear()
	func add_equipment_list() -> CombatEquipmentBind:
		var element = CombatEquipmentBind.new()
		__equipment_list.value.append(element)
		return element

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatBattleStart:
	extends RefCounted
	func _init():
		var service

		__battle_id = PBField.new("battle_id", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __battle_id
		data[__battle_id.tag] = service

		var __unit_list_default: Array[CombatUnit] = []
		__unit_list = PBField.new("unit_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __unit_list_default)
		service = PBServiceField.new()
		service.field = __unit_list
		service.func_ref = Callable(self, "add_unit_list")
		data[__unit_list.tag] = service

	var data = {}

	var __battle_id: PBField
	func has_battle_id() -> bool:
		if __battle_id.value != null:
			return true
		return false
	func get_battle_id() -> String:
		return __battle_id.value
	func clear_battle_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__battle_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_battle_id(value : String) -> void:
		__battle_id.value = value

	var __unit_list: PBField
	func get_unit_list() -> Array[CombatUnit]:
		return __unit_list.value
	func clear_unit_list() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__unit_list.value.clear()
	func add_unit_list() -> CombatUnit:
		var element = CombatUnit.new()
		__unit_list.value.append(element)
		return element

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatAssetDelta:
	extends RefCounted
	func _init():
		var service

		__asset_type = PBField.new("asset_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __asset_type
		data[__asset_type.tag] = service

		__delta = PBField.new("delta", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
		service = PBServiceField.new()
		service.field = __delta
		data[__delta.tag] = service

		__after = PBField.new("after", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __after
		data[__after.tag] = service

	var data = {}

	var __asset_type: PBField
	func has_asset_type() -> bool:
		if __asset_type.value != null:
			return true
		return false
	func get_asset_type():
		return __asset_type.value
	func clear_asset_type() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__asset_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_asset_type(value) -> void:
		__asset_type.value = value

	var __delta: PBField
	func has_delta() -> bool:
		if __delta.value != null:
			return true
		return false
	func get_delta() -> int:
		return __delta.value
	func clear_delta() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__delta.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
	func set_delta(value : int) -> void:
		__delta.value = value

	var __after: PBField
	func has_after() -> bool:
		if __after.value != null:
			return true
		return false
	func get_after() -> int:
		return __after.value
	func clear_after() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_after(value : int) -> void:
		__after.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatStatusDelta:
	extends RefCounted
	func _init():
		var service

		__status_id = PBField.new("status_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __status_id
		data[__status_id.tag] = service

		__delta_type = PBField.new("delta_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __delta_type
		data[__delta_type.tag] = service

		__stack_after = PBField.new("stack_after", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __stack_after
		data[__stack_after.tag] = service

		__expire_round = PBField.new("expire_round", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __expire_round
		data[__expire_round.tag] = service

	var data = {}

	var __status_id: PBField
	func has_status_id() -> bool:
		if __status_id.value != null:
			return true
		return false
	func get_status_id() -> int:
		return __status_id.value
	func clear_status_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__status_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_status_id(value : int) -> void:
		__status_id.value = value

	var __delta_type: PBField
	func has_delta_type() -> bool:
		if __delta_type.value != null:
			return true
		return false
	func get_delta_type():
		return __delta_type.value
	func clear_delta_type() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__delta_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_delta_type(value) -> void:
		__delta_type.value = value

	var __stack_after: PBField
	func has_stack_after() -> bool:
		if __stack_after.value != null:
			return true
		return false
	func get_stack_after() -> int:
		return __stack_after.value
	func clear_stack_after() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__stack_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_stack_after(value : int) -> void:
		__stack_after.value = value

	var __expire_round: PBField
	func has_expire_round() -> bool:
		if __expire_round.value != null:
			return true
		return false
	func get_expire_round() -> int:
		return __expire_round.value
	func clear_expire_round() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__expire_round.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_expire_round(value : int) -> void:
		__expire_round.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatUnitStateDelta:
	extends RefCounted
	func _init():
		var service

		__unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __unit_key
		service.func_ref = Callable(self, "new_unit_key")
		data[__unit_key.tag] = service

		var __asset_delta_list_default: Array[CombatAssetDelta] = []
		__asset_delta_list = PBField.new("asset_delta_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __asset_delta_list_default)
		service = PBServiceField.new()
		service.field = __asset_delta_list
		service.func_ref = Callable(self, "add_asset_delta_list")
		data[__asset_delta_list.tag] = service

		var __status_delta_list_default: Array[CombatStatusDelta] = []
		__status_delta_list = PBField.new("status_delta_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 20, true, __status_delta_list_default)
		service = PBServiceField.new()
		service.field = __status_delta_list
		service.func_ref = Callable(self, "add_status_delta_list")
		data[__status_delta_list.tag] = service

		__alive_changed = PBField.new("alive_changed", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 30, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __alive_changed
		data[__alive_changed.tag] = service

		__alive = PBField.new("alive", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 31, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __alive
		data[__alive.tag] = service

		__escaped_changed = PBField.new("escaped_changed", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 32, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __escaped_changed
		data[__escaped_changed.tag] = service

		__escaped = PBField.new("escaped", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 33, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __escaped
		data[__escaped.tag] = service

	var data = {}

	var __unit_key: PBField
	func has_unit_key() -> bool:
		if __unit_key.value != null:
			return true
		return false
	func get_unit_key() -> CombatUnitKey:
		return __unit_key.value
	func clear_unit_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_unit_key() -> CombatUnitKey:
		__unit_key.value = CombatUnitKey.new()
		return __unit_key.value

	var __asset_delta_list: PBField
	func get_asset_delta_list() -> Array[CombatAssetDelta]:
		return __asset_delta_list.value
	func clear_asset_delta_list() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__asset_delta_list.value.clear()
	func add_asset_delta_list() -> CombatAssetDelta:
		var element = CombatAssetDelta.new()
		__asset_delta_list.value.append(element)
		return element

	var __status_delta_list: PBField
	func get_status_delta_list() -> Array[CombatStatusDelta]:
		return __status_delta_list.value
	func clear_status_delta_list() -> void:
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__status_delta_list.value.clear()
	func add_status_delta_list() -> CombatStatusDelta:
		var element = CombatStatusDelta.new()
		__status_delta_list.value.append(element)
		return element

	var __alive_changed: PBField
	func has_alive_changed() -> bool:
		if __alive_changed.value != null:
			return true
		return false
	func get_alive_changed() -> bool:
		return __alive_changed.value
	func clear_alive_changed() -> void:
		data[30].state = PB_SERVICE_STATE.UNFILLED
		__alive_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_alive_changed(value : bool) -> void:
		__alive_changed.value = value

	var __alive: PBField
	func has_alive() -> bool:
		if __alive.value != null:
			return true
		return false
	func get_alive() -> bool:
		return __alive.value
	func clear_alive() -> void:
		data[31].state = PB_SERVICE_STATE.UNFILLED
		__alive.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_alive(value : bool) -> void:
		__alive.value = value

	var __escaped_changed: PBField
	func has_escaped_changed() -> bool:
		if __escaped_changed.value != null:
			return true
		return false
	func get_escaped_changed() -> bool:
		return __escaped_changed.value
	func clear_escaped_changed() -> void:
		data[32].state = PB_SERVICE_STATE.UNFILLED
		__escaped_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_escaped_changed(value : bool) -> void:
		__escaped_changed.value = value

	var __escaped: PBField
	func has_escaped() -> bool:
		if __escaped.value != null:
			return true
		return false
	func get_escaped() -> bool:
		return __escaped.value
	func clear_escaped() -> void:
		data[33].state = PB_SERVICE_STATE.UNFILLED
		__escaped.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_escaped(value : bool) -> void:
		__escaped.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatPosition:
	extends RefCounted
	func _init():
		var service

		__camp = PBField.new("camp", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __camp
		data[__camp.tag] = service

		__position = PBField.new("position", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __position
		data[__position.tag] = service

	var data = {}

	var __camp: PBField
	func has_camp() -> bool:
		if __camp.value != null:
			return true
		return false
	func get_camp():
		return __camp.value
	func clear_camp() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__camp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_camp(value) -> void:
		__camp.value = value

	var __position: PBField
	func has_position() -> bool:
		if __position.value != null:
			return true
		return false
	func get_position() -> int:
		return __position.value
	func clear_position() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_position(value : int) -> void:
		__position.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatDamageDetail:
	extends RefCounted
	func _init():
		var service

		__displayed_damage = PBField.new("displayed_damage", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __displayed_damage
		data[__displayed_damage.tag] = service

		__applied_hp_damage = PBField.new("applied_hp_damage", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __applied_hp_damage
		data[__applied_hp_damage.tag] = service

		__hp_before = PBField.new("hp_before", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __hp_before
		data[__hp_before.tag] = service

		__hp_after = PBField.new("hp_after", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __hp_after
		data[__hp_after.tag] = service

		var __hit_result_list_default: Array = []
		__hit_result_list = PBField.new("hit_result_list", PB_DATA_TYPE.ENUM, PB_RULE.REPEATED, 5, true, __hit_result_list_default)
		service = PBServiceField.new()
		service.field = __hit_result_list
		data[__hit_result_list.tag] = service

	var data = {}

	var __displayed_damage: PBField
	func has_displayed_damage() -> bool:
		if __displayed_damage.value != null:
			return true
		return false
	func get_displayed_damage() -> int:
		return __displayed_damage.value
	func clear_displayed_damage() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__displayed_damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_displayed_damage(value : int) -> void:
		__displayed_damage.value = value

	var __applied_hp_damage: PBField
	func has_applied_hp_damage() -> bool:
		if __applied_hp_damage.value != null:
			return true
		return false
	func get_applied_hp_damage() -> int:
		return __applied_hp_damage.value
	func clear_applied_hp_damage() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__applied_hp_damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_applied_hp_damage(value : int) -> void:
		__applied_hp_damage.value = value

	var __hp_before: PBField
	func has_hp_before() -> bool:
		if __hp_before.value != null:
			return true
		return false
	func get_hp_before() -> int:
		return __hp_before.value
	func clear_hp_before() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__hp_before.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_hp_before(value : int) -> void:
		__hp_before.value = value

	var __hp_after: PBField
	func has_hp_after() -> bool:
		if __hp_after.value != null:
			return true
		return false
	func get_hp_after() -> int:
		return __hp_after.value
	func clear_hp_after() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__hp_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_hp_after(value : int) -> void:
		__hp_after.value = value

	var __hit_result_list: PBField
	func get_hit_result_list() -> Array:
		return __hit_result_list.value
	func clear_hit_result_list() -> void:
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__hit_result_list.value.clear()
	func add_hit_result_list(value) -> void:
		__hit_result_list.value.append(value)

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatMotionDetail:
	extends RefCounted
	func _init():
		var service

		__unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __unit_key
		service.func_ref = Callable(self, "new_unit_key")
		data[__unit_key.tag] = service

		__motion_type = PBField.new("motion_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __motion_type
		data[__motion_type.tag] = service

		__from_position = PBField.new("from_position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __from_position
		service.func_ref = Callable(self, "new_from_position")
		data[__from_position.tag] = service

		__to_position = PBField.new("to_position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __to_position
		service.func_ref = Callable(self, "new_to_position")
		data[__to_position.tag] = service

	var data = {}

	var __unit_key: PBField
	func has_unit_key() -> bool:
		if __unit_key.value != null:
			return true
		return false
	func get_unit_key() -> CombatUnitKey:
		return __unit_key.value
	func clear_unit_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_unit_key() -> CombatUnitKey:
		__unit_key.value = CombatUnitKey.new()
		return __unit_key.value

	var __motion_type: PBField
	func has_motion_type() -> bool:
		if __motion_type.value != null:
			return true
		return false
	func get_motion_type():
		return __motion_type.value
	func clear_motion_type() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__motion_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_motion_type(value) -> void:
		__motion_type.value = value

	var __from_position: PBField
	func has_from_position() -> bool:
		if __from_position.value != null:
			return true
		return false
	func get_from_position() -> CombatPosition:
		return __from_position.value
	func clear_from_position() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__from_position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_from_position() -> CombatPosition:
		__from_position.value = CombatPosition.new()
		return __from_position.value

	var __to_position: PBField
	func has_to_position() -> bool:
		if __to_position.value != null:
			return true
		return false
	func get_to_position() -> CombatPosition:
		return __to_position.value
	func clear_to_position() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__to_position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_to_position() -> CombatPosition:
		__to_position.value = CombatPosition.new()
		return __to_position.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatKnockdownDetail:
	extends RefCounted
	func _init():
		var service

		__source_unit_key = PBField.new("source_unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __source_unit_key
		service.func_ref = Callable(self, "new_source_unit_key")
		data[__source_unit_key.tag] = service

		__target_unit_key = PBField.new("target_unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __target_unit_key
		service.func_ref = Callable(self, "new_target_unit_key")
		data[__target_unit_key.tag] = service

		__fall_position = PBField.new("fall_position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __fall_position
		service.func_ref = Callable(self, "new_fall_position")
		data[__fall_position.tag] = service

		__return_home_before_fall = PBField.new("return_home_before_fall", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __return_home_before_fall
		data[__return_home_before_fall.tag] = service

	var data = {}

	var __source_unit_key: PBField
	func has_source_unit_key() -> bool:
		if __source_unit_key.value != null:
			return true
		return false
	func get_source_unit_key() -> CombatUnitKey:
		return __source_unit_key.value
	func clear_source_unit_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__source_unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_source_unit_key() -> CombatUnitKey:
		__source_unit_key.value = CombatUnitKey.new()
		return __source_unit_key.value

	var __target_unit_key: PBField
	func has_target_unit_key() -> bool:
		if __target_unit_key.value != null:
			return true
		return false
	func get_target_unit_key() -> CombatUnitKey:
		return __target_unit_key.value
	func clear_target_unit_key() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__target_unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_target_unit_key() -> CombatUnitKey:
		__target_unit_key.value = CombatUnitKey.new()
		return __target_unit_key.value

	var __fall_position: PBField
	func has_fall_position() -> bool:
		if __fall_position.value != null:
			return true
		return false
	func get_fall_position() -> CombatPosition:
		return __fall_position.value
	func clear_fall_position() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__fall_position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_fall_position() -> CombatPosition:
		__fall_position.value = CombatPosition.new()
		return __fall_position.value

	var __return_home_before_fall: PBField
	func has_return_home_before_fall() -> bool:
		if __return_home_before_fall.value != null:
			return true
		return false
	func get_return_home_before_fall() -> bool:
		return __return_home_before_fall.value
	func clear_return_home_before_fall() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__return_home_before_fall.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_return_home_before_fall(value : bool) -> void:
		__return_home_before_fall.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatKnockbackDetail:
	extends RefCounted
	func _init():
		var service

		__source_unit_key = PBField.new("source_unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __source_unit_key
		service.func_ref = Callable(self, "new_source_unit_key")
		data[__source_unit_key.tag] = service

		__target_unit_key = PBField.new("target_unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __target_unit_key
		service.func_ref = Callable(self, "new_target_unit_key")
		data[__target_unit_key.tag] = service

		__knockback_type = PBField.new("knockback_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __knockback_type
		data[__knockback_type.tag] = service

		__from_position = PBField.new("from_position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __from_position
		service.func_ref = Callable(self, "new_from_position")
		data[__from_position.tag] = service

	var data = {}

	var __source_unit_key: PBField
	func has_source_unit_key() -> bool:
		if __source_unit_key.value != null:
			return true
		return false
	func get_source_unit_key() -> CombatUnitKey:
		return __source_unit_key.value
	func clear_source_unit_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__source_unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_source_unit_key() -> CombatUnitKey:
		__source_unit_key.value = CombatUnitKey.new()
		return __source_unit_key.value

	var __target_unit_key: PBField
	func has_target_unit_key() -> bool:
		if __target_unit_key.value != null:
			return true
		return false
	func get_target_unit_key() -> CombatUnitKey:
		return __target_unit_key.value
	func clear_target_unit_key() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__target_unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_target_unit_key() -> CombatUnitKey:
		__target_unit_key.value = CombatUnitKey.new()
		return __target_unit_key.value

	var __knockback_type: PBField
	func has_knockback_type() -> bool:
		if __knockback_type.value != null:
			return true
		return false
	func get_knockback_type():
		return __knockback_type.value
	func clear_knockback_type() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__knockback_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_knockback_type(value) -> void:
		__knockback_type.value = value

	var __from_position: PBField
	func has_from_position() -> bool:
		if __from_position.value != null:
			return true
		return false
	func get_from_position() -> CombatPosition:
		return __from_position.value
	func clear_from_position() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__from_position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_from_position() -> CombatPosition:
		__from_position.value = CombatPosition.new()
		return __from_position.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatEscapeDetail:
	extends RefCounted
	func _init():
		var service

		__unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __unit_key
		service.func_ref = Callable(self, "new_unit_key")
		data[__unit_key.tag] = service

		__succeeded = PBField.new("succeeded", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __succeeded
		data[__succeeded.tag] = service

		__attempt_count = PBField.new("attempt_count", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __attempt_count
		data[__attempt_count.tag] = service

	var data = {}

	var __unit_key: PBField
	func has_unit_key() -> bool:
		if __unit_key.value != null:
			return true
		return false
	func get_unit_key() -> CombatUnitKey:
		return __unit_key.value
	func clear_unit_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_unit_key() -> CombatUnitKey:
		__unit_key.value = CombatUnitKey.new()
		return __unit_key.value

	var __succeeded: PBField
	func has_succeeded() -> bool:
		if __succeeded.value != null:
			return true
		return false
	func get_succeeded() -> bool:
		return __succeeded.value
	func clear_succeeded() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__succeeded.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_succeeded(value : bool) -> void:
		__succeeded.value = value

	var __attempt_count: PBField
	func has_attempt_count() -> bool:
		if __attempt_count.value != null:
			return true
		return false
	func get_attempt_count() -> int:
		return __attempt_count.value
	func clear_attempt_count() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__attempt_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_attempt_count(value : int) -> void:
		__attempt_count.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatEffect:
	extends RefCounted
	func _init():
		var service

		__effect_id = PBField.new("effect_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __effect_id
		data[__effect_id.tag] = service

		__effect_kind = PBField.new("effect_kind", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __effect_kind
		data[__effect_kind.tag] = service

		var __source_unit_key_list_default: Array[CombatUnitKey] = []
		__source_unit_key_list = PBField.new("source_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __source_unit_key_list_default)
		service = PBServiceField.new()
		service.field = __source_unit_key_list
		service.func_ref = Callable(self, "add_source_unit_key_list")
		data[__source_unit_key_list.tag] = service

		var __target_unit_key_list_default: Array[CombatUnitKey] = []
		__target_unit_key_list = PBField.new("target_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 11, true, __target_unit_key_list_default)
		service = PBServiceField.new()
		service.field = __target_unit_key_list
		service.func_ref = Callable(self, "add_target_unit_key_list")
		data[__target_unit_key_list.tag] = service

		var __unit_delta_list_default: Array[CombatUnitStateDelta] = []
		__unit_delta_list = PBField.new("unit_delta_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 20, true, __unit_delta_list_default)
		service = PBServiceField.new()
		service.field = __unit_delta_list
		service.func_ref = Callable(self, "add_unit_delta_list")
		data[__unit_delta_list.tag] = service

		__damage = PBField.new("damage", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 21, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __damage
		service.func_ref = Callable(self, "new_damage")
		data[__damage.tag] = service

		__motion = PBField.new("motion", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 22, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __motion
		service.func_ref = Callable(self, "new_motion")
		data[__motion.tag] = service

		__knockdown = PBField.new("knockdown", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 23, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __knockdown
		service.func_ref = Callable(self, "new_knockdown")
		data[__knockdown.tag] = service

		__knockback = PBField.new("knockback", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 24, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __knockback
		service.func_ref = Callable(self, "new_knockback")
		data[__knockback.tag] = service

		__escape = PBField.new("escape", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 25, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __escape
		service.func_ref = Callable(self, "new_escape")
		data[__escape.tag] = service

		__text = PBField.new("text", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 30, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __text
		data[__text.tag] = service

	var data = {}

	var __effect_id: PBField
	func has_effect_id() -> bool:
		if __effect_id.value != null:
			return true
		return false
	func get_effect_id() -> int:
		return __effect_id.value
	func clear_effect_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__effect_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_effect_id(value : int) -> void:
		__effect_id.value = value

	var __effect_kind: PBField
	func has_effect_kind() -> bool:
		if __effect_kind.value != null:
			return true
		return false
	func get_effect_kind():
		return __effect_kind.value
	func clear_effect_kind() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__effect_kind.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_effect_kind(value) -> void:
		__effect_kind.value = value

	var __source_unit_key_list: PBField
	func get_source_unit_key_list() -> Array[CombatUnitKey]:
		return __source_unit_key_list.value
	func clear_source_unit_key_list() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__source_unit_key_list.value.clear()
	func add_source_unit_key_list() -> CombatUnitKey:
		var element = CombatUnitKey.new()
		__source_unit_key_list.value.append(element)
		return element

	var __target_unit_key_list: PBField
	func get_target_unit_key_list() -> Array[CombatUnitKey]:
		return __target_unit_key_list.value
	func clear_target_unit_key_list() -> void:
		data[11].state = PB_SERVICE_STATE.UNFILLED
		__target_unit_key_list.value.clear()
	func add_target_unit_key_list() -> CombatUnitKey:
		var element = CombatUnitKey.new()
		__target_unit_key_list.value.append(element)
		return element

	var __unit_delta_list: PBField
	func get_unit_delta_list() -> Array[CombatUnitStateDelta]:
		return __unit_delta_list.value
	func clear_unit_delta_list() -> void:
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__unit_delta_list.value.clear()
	func add_unit_delta_list() -> CombatUnitStateDelta:
		var element = CombatUnitStateDelta.new()
		__unit_delta_list.value.append(element)
		return element

	var __damage: PBField
	func has_damage() -> bool:
		if __damage.value != null:
			return true
		return false
	func get_damage() -> CombatDamageDetail:
		return __damage.value
	func clear_damage() -> void:
		data[21].state = PB_SERVICE_STATE.UNFILLED
		__damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_damage() -> CombatDamageDetail:
		__damage.value = CombatDamageDetail.new()
		return __damage.value

	var __motion: PBField
	func has_motion() -> bool:
		if __motion.value != null:
			return true
		return false
	func get_motion() -> CombatMotionDetail:
		return __motion.value
	func clear_motion() -> void:
		data[22].state = PB_SERVICE_STATE.UNFILLED
		__motion.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_motion() -> CombatMotionDetail:
		__motion.value = CombatMotionDetail.new()
		return __motion.value

	var __knockdown: PBField
	func has_knockdown() -> bool:
		if __knockdown.value != null:
			return true
		return false
	func get_knockdown() -> CombatKnockdownDetail:
		return __knockdown.value
	func clear_knockdown() -> void:
		data[23].state = PB_SERVICE_STATE.UNFILLED
		__knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_knockdown() -> CombatKnockdownDetail:
		__knockdown.value = CombatKnockdownDetail.new()
		return __knockdown.value

	var __knockback: PBField
	func has_knockback() -> bool:
		if __knockback.value != null:
			return true
		return false
	func get_knockback() -> CombatKnockbackDetail:
		return __knockback.value
	func clear_knockback() -> void:
		data[24].state = PB_SERVICE_STATE.UNFILLED
		__knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_knockback() -> CombatKnockbackDetail:
		__knockback.value = CombatKnockbackDetail.new()
		return __knockback.value

	var __escape: PBField
	func has_escape() -> bool:
		if __escape.value != null:
			return true
		return false
	func get_escape() -> CombatEscapeDetail:
		return __escape.value
	func clear_escape() -> void:
		data[25].state = PB_SERVICE_STATE.UNFILLED
		__escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_escape() -> CombatEscapeDetail:
		__escape.value = CombatEscapeDetail.new()
		return __escape.value

	var __text: PBField
	func has_text() -> bool:
		if __text.value != null:
			return true
		return false
	func get_text() -> String:
		return __text.value
	func clear_text() -> void:
		data[30].state = PB_SERVICE_STATE.UNFILLED
		__text.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_text(value : String) -> void:
		__text.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatEvent:
	extends RefCounted
	func _init():
		var service

		__event_id = PBField.new("event_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __event_id
		data[__event_id.tag] = service

		__parent_event_id = PBField.new("parent_event_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __parent_event_id
		data[__parent_event_id.tag] = service

		__event_kind = PBField.new("event_kind", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __event_kind
		data[__event_kind.tag] = service

		__skill_id = PBField.new("skill_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __skill_id
		data[__skill_id.tag] = service

		var __source_unit_key_list_default: Array[CombatUnitKey] = []
		__source_unit_key_list = PBField.new("source_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __source_unit_key_list_default)
		service = PBServiceField.new()
		service.field = __source_unit_key_list
		service.func_ref = Callable(self, "add_source_unit_key_list")
		data[__source_unit_key_list.tag] = service

		var __target_unit_key_list_default: Array[CombatUnitKey] = []
		__target_unit_key_list = PBField.new("target_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 11, true, __target_unit_key_list_default)
		service = PBServiceField.new()
		service.field = __target_unit_key_list
		service.func_ref = Callable(self, "add_target_unit_key_list")
		data[__target_unit_key_list.tag] = service

		var __effect_list_default: Array[CombatEffect] = []
		__effect_list = PBField.new("effect_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 20, true, __effect_list_default)
		service = PBServiceField.new()
		service.field = __effect_list
		service.func_ref = Callable(self, "add_effect_list")
		data[__effect_list.tag] = service

		__counter_index = PBField.new("counter_index", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 30, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __counter_index
		data[__counter_index.tag] = service

		__counter_depth = PBField.new("counter_depth", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 31, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __counter_depth
		data[__counter_depth.tag] = service

		__combo_member_order = PBField.new("combo_member_order", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 32, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __combo_member_order
		data[__combo_member_order.tag] = service

		__combo_root_event_id = PBField.new("combo_root_event_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 33, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __combo_root_event_id
		data[__combo_root_event_id.tag] = service

		__segment_index = PBField.new("segment_index", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 34, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __segment_index
		data[__segment_index.tag] = service

		__segment_count = PBField.new("segment_count", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 35, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __segment_count
		data[__segment_count.tag] = service

	var data = {}

	var __event_id: PBField
	func has_event_id() -> bool:
		if __event_id.value != null:
			return true
		return false
	func get_event_id() -> int:
		return __event_id.value
	func clear_event_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__event_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_event_id(value : int) -> void:
		__event_id.value = value

	var __parent_event_id: PBField
	func has_parent_event_id() -> bool:
		if __parent_event_id.value != null:
			return true
		return false
	func get_parent_event_id() -> int:
		return __parent_event_id.value
	func clear_parent_event_id() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__parent_event_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_parent_event_id(value : int) -> void:
		__parent_event_id.value = value

	var __event_kind: PBField
	func has_event_kind() -> bool:
		if __event_kind.value != null:
			return true
		return false
	func get_event_kind():
		return __event_kind.value
	func clear_event_kind() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__event_kind.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_event_kind(value) -> void:
		__event_kind.value = value

	var __skill_id: PBField
	func has_skill_id() -> bool:
		if __skill_id.value != null:
			return true
		return false
	func get_skill_id() -> int:
		return __skill_id.value
	func clear_skill_id() -> void:
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__skill_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_skill_id(value : int) -> void:
		__skill_id.value = value

	var __source_unit_key_list: PBField
	func get_source_unit_key_list() -> Array[CombatUnitKey]:
		return __source_unit_key_list.value
	func clear_source_unit_key_list() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__source_unit_key_list.value.clear()
	func add_source_unit_key_list() -> CombatUnitKey:
		var element = CombatUnitKey.new()
		__source_unit_key_list.value.append(element)
		return element

	var __target_unit_key_list: PBField
	func get_target_unit_key_list() -> Array[CombatUnitKey]:
		return __target_unit_key_list.value
	func clear_target_unit_key_list() -> void:
		data[11].state = PB_SERVICE_STATE.UNFILLED
		__target_unit_key_list.value.clear()
	func add_target_unit_key_list() -> CombatUnitKey:
		var element = CombatUnitKey.new()
		__target_unit_key_list.value.append(element)
		return element

	var __effect_list: PBField
	func get_effect_list() -> Array[CombatEffect]:
		return __effect_list.value
	func clear_effect_list() -> void:
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__effect_list.value.clear()
	func add_effect_list() -> CombatEffect:
		var element = CombatEffect.new()
		__effect_list.value.append(element)
		return element

	var __counter_index: PBField
	func has_counter_index() -> bool:
		if __counter_index.value != null:
			return true
		return false
	func get_counter_index() -> int:
		return __counter_index.value
	func clear_counter_index() -> void:
		data[30].state = PB_SERVICE_STATE.UNFILLED
		__counter_index.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_counter_index(value : int) -> void:
		__counter_index.value = value

	var __counter_depth: PBField
	func has_counter_depth() -> bool:
		if __counter_depth.value != null:
			return true
		return false
	func get_counter_depth() -> int:
		return __counter_depth.value
	func clear_counter_depth() -> void:
		data[31].state = PB_SERVICE_STATE.UNFILLED
		__counter_depth.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_counter_depth(value : int) -> void:
		__counter_depth.value = value

	var __combo_member_order: PBField
	func has_combo_member_order() -> bool:
		if __combo_member_order.value != null:
			return true
		return false
	func get_combo_member_order() -> int:
		return __combo_member_order.value
	func clear_combo_member_order() -> void:
		data[32].state = PB_SERVICE_STATE.UNFILLED
		__combo_member_order.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_combo_member_order(value : int) -> void:
		__combo_member_order.value = value

	var __combo_root_event_id: PBField
	func has_combo_root_event_id() -> bool:
		if __combo_root_event_id.value != null:
			return true
		return false
	func get_combo_root_event_id() -> int:
		return __combo_root_event_id.value
	func clear_combo_root_event_id() -> void:
		data[33].state = PB_SERVICE_STATE.UNFILLED
		__combo_root_event_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_combo_root_event_id(value : int) -> void:
		__combo_root_event_id.value = value

	var __segment_index: PBField
	func has_segment_index() -> bool:
		if __segment_index.value != null:
			return true
		return false
	func get_segment_index() -> int:
		return __segment_index.value
	func clear_segment_index() -> void:
		data[34].state = PB_SERVICE_STATE.UNFILLED
		__segment_index.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_segment_index(value : int) -> void:
		__segment_index.value = value

	var __segment_count: PBField
	func has_segment_count() -> bool:
		if __segment_count.value != null:
			return true
		return false
	func get_segment_count() -> int:
		return __segment_count.value
	func clear_segment_count() -> void:
		data[35].state = PB_SERVICE_STATE.UNFILLED
		__segment_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_segment_count(value : int) -> void:
		__segment_count.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatSettlementReward:
	extends RefCounted
	func _init():
		var service

		__unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __unit_key
		service.func_ref = Callable(self, "new_unit_key")
		data[__unit_key.tag] = service

		__exp_delta = PBField.new("exp_delta", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __exp_delta
		data[__exp_delta.tag] = service

		var __asset_change_list_default: Array[CombatAssetDelta] = []
		__asset_change_list = PBField.new("asset_change_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 3, true, __asset_change_list_default)
		service = PBServiceField.new()
		service.field = __asset_change_list
		service.func_ref = Callable(self, "add_asset_change_list")
		data[__asset_change_list.tag] = service

	var data = {}

	var __unit_key: PBField
	func has_unit_key() -> bool:
		if __unit_key.value != null:
			return true
		return false
	func get_unit_key() -> CombatUnitKey:
		return __unit_key.value
	func clear_unit_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_unit_key() -> CombatUnitKey:
		__unit_key.value = CombatUnitKey.new()
		return __unit_key.value

	var __exp_delta: PBField
	func has_exp_delta() -> bool:
		if __exp_delta.value != null:
			return true
		return false
	func get_exp_delta() -> int:
		return __exp_delta.value
	func clear_exp_delta() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__exp_delta.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_exp_delta(value : int) -> void:
		__exp_delta.value = value

	var __asset_change_list: PBField
	func get_asset_change_list() -> Array[CombatAssetDelta]:
		return __asset_change_list.value
	func clear_asset_change_list() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__asset_change_list.value.clear()
	func add_asset_change_list() -> CombatAssetDelta:
		var element = CombatAssetDelta.new()
		__asset_change_list.value.append(element)
		return element

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatBattleSettlement:
	extends RefCounted
	func _init():
		var service

		__end_reason = PBField.new("end_reason", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __end_reason
		data[__end_reason.tag] = service

		var __winner_unit_key_list_default: Array[CombatUnitKey] = []
		__winner_unit_key_list = PBField.new("winner_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __winner_unit_key_list_default)
		service = PBServiceField.new()
		service.field = __winner_unit_key_list
		service.func_ref = Callable(self, "add_winner_unit_key_list")
		data[__winner_unit_key_list.tag] = service

		var __loser_unit_key_list_default: Array[CombatUnitKey] = []
		__loser_unit_key_list = PBField.new("loser_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 3, true, __loser_unit_key_list_default)
		service = PBServiceField.new()
		service.field = __loser_unit_key_list
		service.func_ref = Callable(self, "add_loser_unit_key_list")
		data[__loser_unit_key_list.tag] = service

		var __reward_list_default: Array[CombatSettlementReward] = []
		__reward_list = PBField.new("reward_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __reward_list_default)
		service = PBServiceField.new()
		service.field = __reward_list
		service.func_ref = Callable(self, "add_reward_list")
		data[__reward_list.tag] = service

	var data = {}

	var __end_reason: PBField
	func has_end_reason() -> bool:
		if __end_reason.value != null:
			return true
		return false
	func get_end_reason():
		return __end_reason.value
	func clear_end_reason() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__end_reason.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_end_reason(value) -> void:
		__end_reason.value = value

	var __winner_unit_key_list: PBField
	func get_winner_unit_key_list() -> Array[CombatUnitKey]:
		return __winner_unit_key_list.value
	func clear_winner_unit_key_list() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__winner_unit_key_list.value.clear()
	func add_winner_unit_key_list() -> CombatUnitKey:
		var element = CombatUnitKey.new()
		__winner_unit_key_list.value.append(element)
		return element

	var __loser_unit_key_list: PBField
	func get_loser_unit_key_list() -> Array[CombatUnitKey]:
		return __loser_unit_key_list.value
	func clear_loser_unit_key_list() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__loser_unit_key_list.value.clear()
	func add_loser_unit_key_list() -> CombatUnitKey:
		var element = CombatUnitKey.new()
		__loser_unit_key_list.value.append(element)
		return element

	var __reward_list: PBField
	func get_reward_list() -> Array[CombatSettlementReward]:
		return __reward_list.value
	func clear_reward_list() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__reward_list.value.clear()
	func add_reward_list() -> CombatSettlementReward:
		var element = CombatSettlementReward.new()
		__reward_list.value.append(element)
		return element

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatAutoEncounterSetReq:
	extends RefCounted
	func _init():
		var service

		__enabled = PBField.new("enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __enabled
		data[__enabled.tag] = service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

	var data = {}

	var __enabled: PBField
	func has_enabled() -> bool:
		if __enabled.value != null:
			return true
		return false
	func get_enabled() -> bool:
		return __enabled.value
	func clear_enabled() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_enabled(value : bool) -> void:
		__enabled.value = value

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatAutoEncounterSetRes:
	extends RefCounted
	func _init():
		var service

		__enabled = PBField.new("enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __enabled
		data[__enabled.tag] = service

		__server_timestamp_ms = PBField.new("server_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __server_timestamp_ms
		data[__server_timestamp_ms.tag] = service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

	var data = {}

	var __enabled: PBField
	func has_enabled() -> bool:
		if __enabled.value != null:
			return true
		return false
	func get_enabled() -> bool:
		return __enabled.value
	func clear_enabled() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_enabled(value : bool) -> void:
		__enabled.value = value

	var __server_timestamp_ms: PBField
	func has_server_timestamp_ms() -> bool:
		if __server_timestamp_ms.value != null:
			return true
		return false
	func get_server_timestamp_ms() -> int:
		return __server_timestamp_ms.value
	func clear_server_timestamp_ms() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__server_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_server_timestamp_ms(value : int) -> void:
		__server_timestamp_ms.value = value

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatBattleStartNotify:
	extends RefCounted
	func _init():
		var service

		__battle_start = PBField.new("battle_start", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __battle_start
		service.func_ref = Callable(self, "new_battle_start")
		data[__battle_start.tag] = service

		__round = PBField.new("round", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __round
		data[__round.tag] = service

	var data = {}

	var __battle_start: PBField
	func has_battle_start() -> bool:
		if __battle_start.value != null:
			return true
		return false
	func get_battle_start() -> CombatBattleStart:
		return __battle_start.value
	func clear_battle_start() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__battle_start.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_battle_start() -> CombatBattleStart:
		__battle_start.value = CombatBattleStart.new()
		return __battle_start.value

	var __round: PBField
	func has_round() -> bool:
		if __round.value != null:
			return true
		return false
	func get_round() -> int:
		return __round.value
	func clear_round() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__round.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_round(value : int) -> void:
		__round.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatAttackSkillArgument:
	extends RefCounted
	func _init():
		var service

		__target_key = PBField.new("target_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __target_key
		service.func_ref = Callable(self, "new_target_key")
		data[__target_key.tag] = service

	var data = {}

	var __target_key: PBField
	func has_target_key() -> bool:
		if __target_key.value != null:
			return true
		return false
	func get_target_key() -> CombatUnitKey:
		return __target_key.value
	func clear_target_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__target_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_target_key() -> CombatUnitKey:
		__target_key.value = CombatUnitKey.new()
		return __target_key.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatDefenseSkillArgument:
	extends RefCounted
	func _init():
		pass

	var data = {}

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatStandbySkillArgument:
	extends RefCounted
	func _init():
		pass

	var data = {}

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatEscapeSkillArgument:
	extends RefCounted
	func _init():
		pass

	var data = {}

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatNoGuardSkillArgument:
	extends RefCounted
	func _init():
		pass

	var data = {}

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatNoTargetSkillArgument:
	extends RefCounted
	func _init():
		pass

	var data = {}

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatSkillAction:
	extends RefCounted
	func _init():
		var service

		__skill_id = PBField.new("skill_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __skill_id
		data[__skill_id.tag] = service

		__attack = PBField.new("attack", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __attack
		service.func_ref = Callable(self, "new_attack")
		data[__attack.tag] = service

		__defense = PBField.new("defense", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __defense
		service.func_ref = Callable(self, "new_defense")
		data[__defense.tag] = service

		__standby = PBField.new("standby", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __standby
		service.func_ref = Callable(self, "new_standby")
		data[__standby.tag] = service

		__escape = PBField.new("escape", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __escape
		service.func_ref = Callable(self, "new_escape")
		data[__escape.tag] = service

		__no_guard = PBField.new("no_guard", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __no_guard
		service.func_ref = Callable(self, "new_no_guard")
		data[__no_guard.tag] = service

		__no_target = PBField.new("no_target", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __no_target
		service.func_ref = Callable(self, "new_no_target")
		data[__no_target.tag] = service

	var data = {}

	enum ArgumentCase {
		ARGUMENT_NOT_SET = 0,
		ATTACK = 2,
		DEFENSE = 3,
		STANDBY = 4,
		ESCAPE = 5,
		NO_GUARD = 6,
		NO_TARGET = 7,
	}
	var _argument_case: int = 0

	var __skill_id: PBField
	func has_skill_id() -> bool:
		if __skill_id.value != null:
			return true
		return false
	func get_skill_id() -> int:
		return __skill_id.value
	func clear_skill_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__skill_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_skill_id(value : int) -> void:
		__skill_id.value = value

	var __attack: PBField
	func has_attack() -> bool:
		return data[2].state == PB_SERVICE_STATE.FILLED
	func get_attack() -> CombatAttackSkillArgument:
		return __attack.value
	func clear_attack() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_attack() -> CombatAttackSkillArgument:
		data[2].state = PB_SERVICE_STATE.FILLED
		_argument_case = 2
		__defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__standby.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__no_guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__no_target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__attack.value = CombatAttackSkillArgument.new()
		return __attack.value

	var __defense: PBField
	func has_defense() -> bool:
		return data[3].state == PB_SERVICE_STATE.FILLED
	func get_defense() -> CombatDefenseSkillArgument:
		return __defense.value
	func clear_defense() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_defense() -> CombatDefenseSkillArgument:
		__attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[2].state = PB_SERVICE_STATE.UNFILLED
		data[3].state = PB_SERVICE_STATE.FILLED
		_argument_case = 3
		__standby.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__no_guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__no_target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__defense.value = CombatDefenseSkillArgument.new()
		return __defense.value

	var __standby: PBField
	func has_standby() -> bool:
		return data[4].state == PB_SERVICE_STATE.FILLED
	func get_standby() -> CombatStandbySkillArgument:
		return __standby.value
	func clear_standby() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__standby.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_standby() -> CombatStandbySkillArgument:
		__attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[3].state = PB_SERVICE_STATE.UNFILLED
		data[4].state = PB_SERVICE_STATE.FILLED
		_argument_case = 4
		__escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__no_guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__no_target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__standby.value = CombatStandbySkillArgument.new()
		return __standby.value

	var __escape: PBField
	func has_escape() -> bool:
		return data[5].state == PB_SERVICE_STATE.FILLED
	func get_escape() -> CombatEscapeSkillArgument:
		return __escape.value
	func clear_escape() -> void:
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_escape() -> CombatEscapeSkillArgument:
		__attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__standby.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[4].state = PB_SERVICE_STATE.UNFILLED
		data[5].state = PB_SERVICE_STATE.FILLED
		_argument_case = 5
		__no_guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__no_target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__escape.value = CombatEscapeSkillArgument.new()
		return __escape.value

	var __no_guard: PBField
	func has_no_guard() -> bool:
		return data[6].state == PB_SERVICE_STATE.FILLED
	func get_no_guard() -> CombatNoGuardSkillArgument:
		return __no_guard.value
	func clear_no_guard() -> void:
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__no_guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_no_guard() -> CombatNoGuardSkillArgument:
		__attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__standby.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[5].state = PB_SERVICE_STATE.UNFILLED
		data[6].state = PB_SERVICE_STATE.FILLED
		_argument_case = 6
		__no_target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__no_guard.value = CombatNoGuardSkillArgument.new()
		return __no_guard.value

	var __no_target: PBField
	func has_no_target() -> bool:
		return data[7].state == PB_SERVICE_STATE.FILLED
	func get_no_target() -> CombatNoTargetSkillArgument:
		return __no_target.value
	func clear_no_target() -> void:
		data[7].state = PB_SERVICE_STATE.UNFILLED
		__no_target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_no_target() -> CombatNoTargetSkillArgument:
		__attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__standby.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__no_guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		data[6].state = PB_SERVICE_STATE.UNFILLED
		data[7].state = PB_SERVICE_STATE.FILLED
		_argument_case = 7
		__no_target.value = CombatNoTargetSkillArgument.new()
		return __no_target.value

	func get_argument_case() -> int:
		return _argument_case
	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatRoundActionReq:
	extends RefCounted
	func _init():
		var service

		__battle_id = PBField.new("battle_id", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __battle_id
		data[__battle_id.tag] = service

		__round = PBField.new("round", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __round
		data[__round.tag] = service

		__unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __unit_key
		service.func_ref = Callable(self, "new_unit_key")
		data[__unit_key.tag] = service

		__action = PBField.new("action", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __action
		service.func_ref = Callable(self, "new_action")
		data[__action.tag] = service

	var data = {}

	var __battle_id: PBField
	func has_battle_id() -> bool:
		if __battle_id.value != null:
			return true
		return false
	func get_battle_id() -> String:
		return __battle_id.value
	func clear_battle_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__battle_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_battle_id(value : String) -> void:
		__battle_id.value = value

	var __round: PBField
	func has_round() -> bool:
		if __round.value != null:
			return true
		return false
	func get_round() -> int:
		return __round.value
	func clear_round() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__round.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_round(value : int) -> void:
		__round.value = value

	var __unit_key: PBField
	func has_unit_key() -> bool:
		if __unit_key.value != null:
			return true
		return false
	func get_unit_key() -> CombatUnitKey:
		return __unit_key.value
	func clear_unit_key() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_unit_key() -> CombatUnitKey:
		__unit_key.value = CombatUnitKey.new()
		return __unit_key.value

	var __action: PBField
	func has_action() -> bool:
		if __action.value != null:
			return true
		return false
	func get_action() -> CombatSkillAction:
		return __action.value
	func clear_action() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__action.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_action() -> CombatSkillAction:
		__action.value = CombatSkillAction.new()
		return __action.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatRoundActionRes:
	extends RefCounted
	func _init():
		var service

		__battle_id = PBField.new("battle_id", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __battle_id
		data[__battle_id.tag] = service

		__round = PBField.new("round", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __round
		data[__round.tag] = service

		__unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __unit_key
		service.func_ref = Callable(self, "new_unit_key")
		data[__unit_key.tag] = service

	var data = {}

	var __battle_id: PBField
	func has_battle_id() -> bool:
		if __battle_id.value != null:
			return true
		return false
	func get_battle_id() -> String:
		return __battle_id.value
	func clear_battle_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__battle_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_battle_id(value : String) -> void:
		__battle_id.value = value

	var __round: PBField
	func has_round() -> bool:
		if __round.value != null:
			return true
		return false
	func get_round() -> int:
		return __round.value
	func clear_round() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__round.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_round(value : int) -> void:
		__round.value = value

	var __unit_key: PBField
	func has_unit_key() -> bool:
		if __unit_key.value != null:
			return true
		return false
	func get_unit_key() -> CombatUnitKey:
		return __unit_key.value
	func clear_unit_key() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_unit_key() -> CombatUnitKey:
		__unit_key.value = CombatUnitKey.new()
		return __unit_key.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatRoundResultNotify:
	extends RefCounted
	func _init():
		var service

		__battle_id = PBField.new("battle_id", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __battle_id
		data[__battle_id.tag] = service

		__round = PBField.new("round", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __round
		data[__round.tag] = service

		var __event_list_default: Array[CombatEvent] = []
		__event_list = PBField.new("event_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __event_list_default)
		service = PBServiceField.new()
		service.field = __event_list
		service.func_ref = Callable(self, "add_event_list")
		data[__event_list.tag] = service

		__battle_finished = PBField.new("battle_finished", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 20, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
		service = PBServiceField.new()
		service.field = __battle_finished
		data[__battle_finished.tag] = service

		__settlement = PBField.new("settlement", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 21, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __settlement
		service.func_ref = Callable(self, "new_settlement")
		data[__settlement.tag] = service

	var data = {}

	var __battle_id: PBField
	func has_battle_id() -> bool:
		if __battle_id.value != null:
			return true
		return false
	func get_battle_id() -> String:
		return __battle_id.value
	func clear_battle_id() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__battle_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_battle_id(value : String) -> void:
		__battle_id.value = value

	var __round: PBField
	func has_round() -> bool:
		if __round.value != null:
			return true
		return false
	func get_round() -> int:
		return __round.value
	func clear_round() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__round.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_round(value : int) -> void:
		__round.value = value

	var __event_list: PBField
	func get_event_list() -> Array[CombatEvent]:
		return __event_list.value
	func clear_event_list() -> void:
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__event_list.value.clear()
	func add_event_list() -> CombatEvent:
		var element = CombatEvent.new()
		__event_list.value.append(element)
		return element

	var __battle_finished: PBField
	func has_battle_finished() -> bool:
		if __battle_finished.value != null:
			return true
		return false
	func get_battle_finished() -> bool:
		return __battle_finished.value
	func clear_battle_finished() -> void:
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__battle_finished.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
	func set_battle_finished(value : bool) -> void:
		__battle_finished.value = value

	var __settlement: PBField
	func has_settlement() -> bool:
		if __settlement.value != null:
			return true
		return false
	func get_settlement() -> CombatBattleSettlement:
		return __settlement.value
	func clear_settlement() -> void:
		data[21].state = PB_SERVICE_STATE.UNFILLED
		__settlement.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_settlement() -> CombatBattleSettlement:
		__settlement.value = CombatBattleSettlement.new()
		return __settlement.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatFlowCompleteReq:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CombatFlowCompleteRes:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class KV:
	extends RefCounted
	func _init():
		var service

		__key = PBField.new("key", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __key
		data[__key.tag] = service

		__value = PBField.new("value", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __value
		data[__value.tag] = service

	var data = {}

	var __key: PBField
	func has_key() -> bool:
		if __key.value != null:
			return true
		return false
	func get_key() -> int:
		return __key.value
	func clear_key() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_key(value : int) -> void:
		__key.value = value

	var __value: PBField
	func has_value() -> bool:
		if __value.value != null:
			return true
		return false
	func get_value() -> int:
		return __value.value
	func clear_value() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_value(value : int) -> void:
		__value.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class Rect:
	extends RefCounted
	func _init():
		var service

		__pos = PBField.new("pos", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __pos
		service.func_ref = Callable(self, "new_pos")
		data[__pos.tag] = service

		__width = PBField.new("width", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
		service = PBServiceField.new()
		service.field = __width
		data[__width.tag] = service

		__height = PBField.new("height", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
		service = PBServiceField.new()
		service.field = __height
		data[__height.tag] = service

	var data = {}

	var __pos: PBField
	func has_pos() -> bool:
		if __pos.value != null:
			return true
		return false
	func get_pos() -> Point:
		return __pos.value
	func clear_pos() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__pos.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_pos() -> Point:
		__pos.value = Point.new()
		return __pos.value

	var __width: PBField
	func has_width() -> bool:
		if __width.value != null:
			return true
		return false
	func get_width() -> int:
		return __width.value
	func clear_width() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__width.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
	func set_width(value : int) -> void:
		__width.value = value

	var __height: PBField
	func has_height() -> bool:
		if __height.value != null:
			return true
		return false
	func get_height() -> int:
		return __height.value
	func clear_height() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__height.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
	func set_height(value : int) -> void:
		__height.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class Point:
	extends RefCounted
	func _init():
		var service

		__x = PBField.new("x", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
		service = PBServiceField.new()
		service.field = __x
		data[__x.tag] = service

		__y = PBField.new("y", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
		service = PBServiceField.new()
		service.field = __y
		data[__y.tag] = service

	var data = {}

	var __x: PBField
	func has_x() -> bool:
		if __x.value != null:
			return true
		return false
	func get_x() -> int:
		return __x.value
	func clear_x() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__x.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
	func set_x(value : int) -> void:
		__x.value = value

	var __y: PBField
	func has_y() -> bool:
		if __y.value != null:
			return true
		return false
	func get_y() -> int:
		return __y.value
	func clear_y() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__y.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
	func set_y(value : int) -> void:
		__y.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

enum LevelRange {
	LevelRange_Unknow = 0,
	LevelRange_Min = 1,
	LevelRange_Max = 140
}

enum Constants {
	Constants_Unknow = 0,
	Constants_Character_Name_Max_Length = 12
}

enum EquipmentType {
	EquipmentType_Unknow = 0,
	EquipmentType_Necklace = 1,
	EquipmentType_Helmet = 2,
	EquipmentType_Ring = 3,
	EquipmentType_Weapon = 4,
	EquipmentType_Chest = 5,
	EquipmentType_Shield = 6,
	EquipmentType_Gloves = 7,
	EquipmentType_Belt = 8,
	EquipmentType_Boots = 9,
	EquipmentType_Max = 10
}

class EquipmentRecord:
	extends RefCounted
	func _init():
		var service

		__uuid = PBField.new("uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __uuid
		data[__uuid.tag] = service

		var __record_base_map_default: Array = []
		__record_base_map = PBField.new("record_base_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 10, true, __record_base_map_default)
		service = PBServiceField.new()
		service.field = __record_base_map
		service.func_ref = Callable(self, "add_empty_record_base_map")
		data[__record_base_map.tag] = service

		var __record_map_default: Array = []
		__record_map = PBField.new("record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 1000, true, __record_map_default)
		service = PBServiceField.new()
		service.field = __record_map
		service.func_ref = Callable(self, "add_empty_record_map")
		data[__record_map.tag] = service

	var data = {}

	var __uuid: PBField
	func has_uuid() -> bool:
		if __uuid.value != null:
			return true
		return false
	func get_uuid() -> int:
		return __uuid.value
	func clear_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_uuid(value : int) -> void:
		__uuid.value = value

	var __record_base_map: PBField
	func get_raw_record_base_map():
		return __record_base_map.value
	func get_record_base_map():
		return PBPacker.construct_map(__record_base_map.value)
	func clear_record_base_map():
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__record_base_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_record_base_map() -> EquipmentRecord.map_type_record_base_map:
		var element = EquipmentRecord.map_type_record_base_map.new()
		__record_base_map.value.append(element)
		return element
	func add_record_base_map(a_key, a_value) -> void:
		var idx = -1
		for i in range(__record_base_map.value.size()):
			if __record_base_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = EquipmentRecord.map_type_record_base_map.new()
		element.set_key(a_key)
		element.set_value(a_value)
		if idx != -1:
			__record_base_map.value[idx] = element
		else:
			__record_base_map.value.append(element)

	var __record_map: PBField
	func get_raw_record_map():
		return __record_map.value
	func get_record_map():
		return PBPacker.construct_map(__record_map.value)
	func clear_record_map():
		data[1000].state = PB_SERVICE_STATE.UNFILLED
		__record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_record_map() -> EquipmentRecord.map_type_record_map:
		var element = EquipmentRecord.map_type_record_map.new()
		__record_map.value.append(element)
		return element
	func add_record_map(a_key) -> RecordPrimary:
		var idx = -1
		for i in range(__record_map.value.size()):
			if __record_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = EquipmentRecord.map_type_record_map.new()
		element.set_key(a_key)
		if idx != -1:
			__record_map.value[idx] = element
		else:
			__record_map.value.append(element)
		return element.new_value()

	class map_type_record_base_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> int:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_value(value : int) -> void:
			__value.value = value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	class map_type_record_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			service.func_ref = Callable(self, "new_value")
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> RecordPrimary:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		func new_value() -> RecordPrimary:
			__value.value = RecordPrimary.new()
			return __value.value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

enum EquipmentRecordBase {
	EquipmentRecordBase_Unknow = 0,
	EquipmentRecordBase_DamagePercent = 10000,
	EquipmentRecordBase_CritRate = 10001,
	EquipmentRecordBase_CritDamageBonusRate = 10002
}

enum EquipmentRecordPrimary {
	EquipmentRecordPrimary_Unknow = 0,
	EquipmentRecordPrimary_Slot = 1
}

enum EquipmentRecordSecondary {
	EquipmentRecordSecondary_Unknow = 0,
	EquipmentRecordSecondary_Slot_Data = 1
}

enum MsgID {
	MsgIDUnknown_CMD = 0,
	AccountVerifyReq_CMD = 1,
	AccountVerifyRes_CMD = 2,
	AccountOfflineReq_CMD = 3,
	AccountHeartbeatReq_CMD = 17,
	AccountHeartbeatRes_CMD = 18,
	AccountRecordReq_CMD = 19,
	AccountRecordRes_CMD = 20,
	CharacterCreateReq_CMD = 21,
	CharacterCreateRes_CMD = 22,
	RobotPingReq_CMD = 23,
	RobotPingRes_CMD = 24,
	CharacterOnlineReq_CMD = 25,
	CharacterOnlineRes_CMD = 26,
	CharacterOfflineReq_CMD = 33,
	CharacterOfflineRes_CMD = 34,
	SceneEnterReq_CMD = 35,
	SceneEnterRes_CMD = 36,
	PetCarryStatusSetReq_CMD = 37,
	PetCarryStatusSetRes_CMD = 38,
	CombatAutoEncounterSetReq_CMD = 1048577,
	CombatAutoEncounterSetRes_CMD = 1048578,
	CombatBattleStartNotify_CMD = 1048580,
	CombatRoundActionReq_CMD = 1048581,
	CombatRoundActionRes_CMD = 1048582,
	CombatRoundResultNotify_CMD = 1048584,
	CombatFlowCompleteReq_CMD = 1048585,
	CombatFlowCompleteRes_CMD = 16777232
}

class AccountVerifyReq:
	extends RefCounted
	func _init():
		var service

		__aid = PBField.new("aid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __aid
		data[__aid.tag] = service

		__connect_ticket = PBField.new("connect_ticket", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __connect_ticket
		data[__connect_ticket.tag] = service

	var data = {}

	var __aid: PBField
	func has_aid() -> bool:
		if __aid.value != null:
			return true
		return false
	func get_aid() -> int:
		return __aid.value
	func clear_aid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__aid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_aid(value : int) -> void:
		__aid.value = value

	var __connect_ticket: PBField
	func has_connect_ticket() -> bool:
		if __connect_ticket.value != null:
			return true
		return false
	func get_connect_ticket() -> String:
		return __connect_ticket.value
	func clear_connect_ticket() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__connect_ticket.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_connect_ticket(value : String) -> void:
		__connect_ticket.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class AccountVerifyRes:
	extends RefCounted
	func _init():
		var service

		__server_timestamp_ms = PBField.new("server_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __server_timestamp_ms
		data[__server_timestamp_ms.tag] = service

		__heartbeat_session = PBField.new("heartbeat_session", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __heartbeat_session
		data[__heartbeat_session.tag] = service

	var data = {}

	var __server_timestamp_ms: PBField
	func has_server_timestamp_ms() -> bool:
		if __server_timestamp_ms.value != null:
			return true
		return false
	func get_server_timestamp_ms() -> int:
		return __server_timestamp_ms.value
	func clear_server_timestamp_ms() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__server_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_server_timestamp_ms(value : int) -> void:
		__server_timestamp_ms.value = value

	var __heartbeat_session: PBField
	func has_heartbeat_session() -> bool:
		if __heartbeat_session.value != null:
			return true
		return false
	func get_heartbeat_session() -> String:
		return __heartbeat_session.value
	func clear_heartbeat_session() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__heartbeat_session.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_heartbeat_session(value : String) -> void:
		__heartbeat_session.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class AccountOfflineReq:
	extends RefCounted
	func _init():
		var service

		__reason = PBField.new("reason", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __reason
		data[__reason.tag] = service

	var data = {}

	var __reason: PBField
	func has_reason() -> bool:
		if __reason.value != null:
			return true
		return false
	func get_reason() -> int:
		return __reason.value
	func clear_reason() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__reason.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_reason(value : int) -> void:
		__reason.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class AccountHeartbeatReq:
	extends RefCounted
	func _init():
		var service

		__last_heartbeat_session = PBField.new("last_heartbeat_session", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __last_heartbeat_session
		data[__last_heartbeat_session.tag] = service

	var data = {}

	var __last_heartbeat_session: PBField
	func has_last_heartbeat_session() -> bool:
		if __last_heartbeat_session.value != null:
			return true
		return false
	func get_last_heartbeat_session() -> String:
		return __last_heartbeat_session.value
	func clear_last_heartbeat_session() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__last_heartbeat_session.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_last_heartbeat_session(value : String) -> void:
		__last_heartbeat_session.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class AccountHeartbeatRes:
	extends RefCounted
	func _init():
		var service

		__server_timestamp_ms = PBField.new("server_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __server_timestamp_ms
		data[__server_timestamp_ms.tag] = service

		__next_heartbeat_session = PBField.new("next_heartbeat_session", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __next_heartbeat_session
		data[__next_heartbeat_session.tag] = service

	var data = {}

	var __server_timestamp_ms: PBField
	func has_server_timestamp_ms() -> bool:
		if __server_timestamp_ms.value != null:
			return true
		return false
	func get_server_timestamp_ms() -> int:
		return __server_timestamp_ms.value
	func clear_server_timestamp_ms() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__server_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_server_timestamp_ms(value : int) -> void:
		__server_timestamp_ms.value = value

	var __next_heartbeat_session: PBField
	func has_next_heartbeat_session() -> bool:
		if __next_heartbeat_session.value != null:
			return true
		return false
	func get_next_heartbeat_session() -> String:
		return __next_heartbeat_session.value
	func clear_next_heartbeat_session() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__next_heartbeat_session.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_next_heartbeat_session(value : String) -> void:
		__next_heartbeat_session.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class AccountRecordReq:
	extends RefCounted
	func _init():
		pass

	var data = {}

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class AccountRecordRes:
	extends RefCounted
	func _init():
		var service

		__account_record = PBField.new("account_record", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __account_record
		service.func_ref = Callable(self, "new_account_record")
		data[__account_record.tag] = service

	var data = {}

	var __account_record: PBField
	func has_account_record() -> bool:
		if __account_record.value != null:
			return true
		return false
	func get_account_record() -> AccountRecord:
		return __account_record.value
	func clear_account_record() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__account_record.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_account_record() -> AccountRecord:
		__account_record.value = AccountRecord.new()
		return __account_record.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterCreateReq:
	extends RefCounted
	func _init():
		var service

		__character_slot_index = PBField.new("character_slot_index", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __character_slot_index
		data[__character_slot_index.tag] = service

		__character_id = PBField.new("character_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __character_id
		data[__character_id.tag] = service

		__character_nick = PBField.new("character_nick", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __character_nick
		data[__character_nick.tag] = service

		__character_elemental = PBField.new("character_elemental", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __character_elemental
		service.func_ref = Callable(self, "new_character_elemental")
		data[__character_elemental.tag] = service

		__character_attribute = PBField.new("character_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __character_attribute
		service.func_ref = Callable(self, "new_character_attribute")
		data[__character_attribute.tag] = service

	var data = {}

	var __character_slot_index: PBField
	func has_character_slot_index() -> bool:
		if __character_slot_index.value != null:
			return true
		return false
	func get_character_slot_index() -> int:
		return __character_slot_index.value
	func clear_character_slot_index() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_slot_index.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_character_slot_index(value : int) -> void:
		__character_slot_index.value = value

	var __character_id: PBField
	func has_character_id() -> bool:
		if __character_id.value != null:
			return true
		return false
	func get_character_id() -> int:
		return __character_id.value
	func clear_character_id() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__character_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_character_id(value : int) -> void:
		__character_id.value = value

	var __character_nick: PBField
	func has_character_nick() -> bool:
		if __character_nick.value != null:
			return true
		return false
	func get_character_nick() -> String:
		return __character_nick.value
	func clear_character_nick() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__character_nick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_character_nick(value : String) -> void:
		__character_nick.value = value

	var __character_elemental: PBField
	func has_character_elemental() -> bool:
		if __character_elemental.value != null:
			return true
		return false
	func get_character_elemental() -> ElementalPoints:
		return __character_elemental.value
	func clear_character_elemental() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__character_elemental.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_character_elemental() -> ElementalPoints:
		__character_elemental.value = ElementalPoints.new()
		return __character_elemental.value

	var __character_attribute: PBField
	func has_character_attribute() -> bool:
		if __character_attribute.value != null:
			return true
		return false
	func get_character_attribute() -> CharacterAttributePoints:
		return __character_attribute.value
	func clear_character_attribute() -> void:
		data[5].state = PB_SERVICE_STATE.UNFILLED
		__character_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_character_attribute() -> CharacterAttributePoints:
		__character_attribute.value = CharacterAttributePoints.new()
		return __character_attribute.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterCreateRes:
	extends RefCounted
	func _init():
		var service

		__account_record = PBField.new("account_record", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __account_record
		service.func_ref = Callable(self, "new_account_record")
		data[__account_record.tag] = service

	var data = {}

	var __account_record: PBField
	func has_account_record() -> bool:
		if __account_record.value != null:
			return true
		return false
	func get_account_record() -> AccountRecord:
		return __account_record.value
	func clear_account_record() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__account_record.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_account_record() -> AccountRecord:
		__account_record.value = AccountRecord.new()
		return __account_record.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class RobotPingReq:
	extends RefCounted
	func _init():
		var service

		__seq = PBField.new("seq", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __seq
		data[__seq.tag] = service

		__client_timestamp_ms = PBField.new("client_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __client_timestamp_ms
		data[__client_timestamp_ms.tag] = service

		__payload = PBField.new("payload", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __payload
		data[__payload.tag] = service

	var data = {}

	var __seq: PBField
	func has_seq() -> bool:
		if __seq.value != null:
			return true
		return false
	func get_seq() -> int:
		return __seq.value
	func clear_seq() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__seq.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_seq(value : int) -> void:
		__seq.value = value

	var __client_timestamp_ms: PBField
	func has_client_timestamp_ms() -> bool:
		if __client_timestamp_ms.value != null:
			return true
		return false
	func get_client_timestamp_ms() -> int:
		return __client_timestamp_ms.value
	func clear_client_timestamp_ms() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__client_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_client_timestamp_ms(value : int) -> void:
		__client_timestamp_ms.value = value

	var __payload: PBField
	func has_payload() -> bool:
		if __payload.value != null:
			return true
		return false
	func get_payload() -> String:
		return __payload.value
	func clear_payload() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__payload.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_payload(value : String) -> void:
		__payload.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class RobotPingRes:
	extends RefCounted
	func _init():
		var service

		__seq = PBField.new("seq", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __seq
		data[__seq.tag] = service

		__client_timestamp_ms = PBField.new("client_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __client_timestamp_ms
		data[__client_timestamp_ms.tag] = service

		__server_timestamp_ms = PBField.new("server_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __server_timestamp_ms
		data[__server_timestamp_ms.tag] = service

		__payload = PBField.new("payload", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __payload
		data[__payload.tag] = service

	var data = {}

	var __seq: PBField
	func has_seq() -> bool:
		if __seq.value != null:
			return true
		return false
	func get_seq() -> int:
		return __seq.value
	func clear_seq() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__seq.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_seq(value : int) -> void:
		__seq.value = value

	var __client_timestamp_ms: PBField
	func has_client_timestamp_ms() -> bool:
		if __client_timestamp_ms.value != null:
			return true
		return false
	func get_client_timestamp_ms() -> int:
		return __client_timestamp_ms.value
	func clear_client_timestamp_ms() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__client_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_client_timestamp_ms(value : int) -> void:
		__client_timestamp_ms.value = value

	var __server_timestamp_ms: PBField
	func has_server_timestamp_ms() -> bool:
		if __server_timestamp_ms.value != null:
			return true
		return false
	func get_server_timestamp_ms() -> int:
		return __server_timestamp_ms.value
	func clear_server_timestamp_ms() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__server_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_server_timestamp_ms(value : int) -> void:
		__server_timestamp_ms.value = value

	var __payload: PBField
	func has_payload() -> bool:
		if __payload.value != null:
			return true
		return false
	func get_payload() -> String:
		return __payload.value
	func clear_payload() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__payload.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_payload(value : String) -> void:
		__payload.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterOnlineReq:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterOnlineRes:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

		__luck_state = PBField.new("luck_state", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __luck_state
		service.func_ref = Callable(self, "new_luck_state")
		data[__luck_state.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	var __luck_state: PBField
	func has_luck_state() -> bool:
		if __luck_state.value != null:
			return true
		return false
	func get_luck_state() -> CharacterLuckState:
		return __luck_state.value
	func clear_luck_state() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__luck_state.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_luck_state() -> CharacterLuckState:
		__luck_state.value = CharacterLuckState.new()
		return __luck_state.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterOfflineReq:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class CharacterOfflineRes:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class SceneEnterReq:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

		__scene_id = PBField.new("scene_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __scene_id
		data[__scene_id.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	var __scene_id: PBField
	func has_scene_id() -> bool:
		if __scene_id.value != null:
			return true
		return false
	func get_scene_id() -> int:
		return __scene_id.value
	func clear_scene_id() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__scene_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_scene_id(value : int) -> void:
		__scene_id.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class SceneEnterRes:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

		__scene_id = PBField.new("scene_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
		service = PBServiceField.new()
		service.field = __scene_id
		data[__scene_id.tag] = service

		__server_timestamp_ms = PBField.new("server_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __server_timestamp_ms
		data[__server_timestamp_ms.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	var __scene_id: PBField
	func has_scene_id() -> bool:
		if __scene_id.value != null:
			return true
		return false
	func get_scene_id() -> int:
		return __scene_id.value
	func clear_scene_id() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__scene_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
	func set_scene_id(value : int) -> void:
		__scene_id.value = value

	var __server_timestamp_ms: PBField
	func has_server_timestamp_ms() -> bool:
		if __server_timestamp_ms.value != null:
			return true
		return false
	func get_server_timestamp_ms() -> int:
		return __server_timestamp_ms.value
	func clear_server_timestamp_ms() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__server_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_server_timestamp_ms(value : int) -> void:
		__server_timestamp_ms.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class PetCarryStatusSetReq:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

		__pet_uuid = PBField.new("pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __pet_uuid
		data[__pet_uuid.tag] = service

		__carry_status = PBField.new("carry_status", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __carry_status
		data[__carry_status.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	var __pet_uuid: PBField
	func has_pet_uuid() -> bool:
		if __pet_uuid.value != null:
			return true
		return false
	func get_pet_uuid() -> int:
		return __pet_uuid.value
	func clear_pet_uuid() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_pet_uuid(value : int) -> void:
		__pet_uuid.value = value

	var __carry_status: PBField
	func has_carry_status() -> bool:
		if __carry_status.value != null:
			return true
		return false
	func get_carry_status():
		return __carry_status.value
	func clear_carry_status() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__carry_status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_carry_status(value) -> void:
		__carry_status.value = value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

class PetCarryStatusSetRes:
	extends RefCounted
	func _init():
		var service

		__character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __character_uuid
		data[__character_uuid.tag] = service

		__pet_uuid = PBField.new("pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __pet_uuid
		data[__pet_uuid.tag] = service

		__carry_status = PBField.new("carry_status", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
		service = PBServiceField.new()
		service.field = __carry_status
		data[__carry_status.tag] = service

		__account_record = PBField.new("account_record", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
		service = PBServiceField.new()
		service.field = __account_record
		service.func_ref = Callable(self, "new_account_record")
		data[__account_record.tag] = service

	var data = {}

	var __character_uuid: PBField
	func has_character_uuid() -> bool:
		if __character_uuid.value != null:
			return true
		return false
	func get_character_uuid() -> int:
		return __character_uuid.value
	func clear_character_uuid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_character_uuid(value : int) -> void:
		__character_uuid.value = value

	var __pet_uuid: PBField
	func has_pet_uuid() -> bool:
		if __pet_uuid.value != null:
			return true
		return false
	func get_pet_uuid() -> int:
		return __pet_uuid.value
	func clear_pet_uuid() -> void:
		data[2].state = PB_SERVICE_STATE.UNFILLED
		__pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_pet_uuid(value : int) -> void:
		__pet_uuid.value = value

	var __carry_status: PBField
	func has_carry_status() -> bool:
		if __carry_status.value != null:
			return true
		return false
	func get_carry_status():
		return __carry_status.value
	func clear_carry_status() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__carry_status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
	func set_carry_status(value) -> void:
		__carry_status.value = value

	var __account_record: PBField
	func has_account_record() -> bool:
		if __account_record.value != null:
			return true
		return false
	func get_account_record() -> AccountRecord:
		return __account_record.value
	func clear_account_record() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__account_record.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
	func new_account_record() -> AccountRecord:
		__account_record.value = AccountRecord.new()
		return __account_record.value

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

enum AccountRecordLimit {
	AccountRecordLimit_Unspecified = 0,
	AccountRecordLimit_MaxCharacterSlotCount = 5,
	AccountRecordLimit_MaxPetWarehouseCount = 100
}

class AccountRecord:
	extends RefCounted
	func _init():
		var service

		__aid = PBField.new("aid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __aid
		data[__aid.tag] = service

		__account = PBField.new("account", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
		service = PBServiceField.new()
		service.field = __account
		data[__account.tag] = service

		__create_timestamp_ms = PBField.new("create_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
		service = PBServiceField.new()
		service.field = __create_timestamp_ms
		data[__create_timestamp_ms.tag] = service

		__used_uuid = PBField.new("used_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
		service = PBServiceField.new()
		service.field = __used_uuid
		data[__used_uuid.tag] = service

		var __asset_map_default: Array = []
		__asset_map = PBField.new("asset_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 10, true, __asset_map_default)
		service = PBServiceField.new()
		service.field = __asset_map
		service.func_ref = Callable(self, "add_empty_asset_map")
		data[__asset_map.tag] = service

		var __character_record_list_default: Array[CharacterRecord] = []
		__character_record_list = PBField.new("character_record_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 20, true, __character_record_list_default)
		service = PBServiceField.new()
		service.field = __character_record_list
		service.func_ref = Callable(self, "add_character_record_list")
		data[__character_record_list.tag] = service

		var __pet_warehouse_record_map_default: Array = []
		__pet_warehouse_record_map = PBField.new("pet_warehouse_record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 30, true, __pet_warehouse_record_map_default)
		service = PBServiceField.new()
		service.field = __pet_warehouse_record_map
		service.func_ref = Callable(self, "add_empty_pet_warehouse_record_map")
		data[__pet_warehouse_record_map.tag] = service

	var data = {}

	var __aid: PBField
	func has_aid() -> bool:
		if __aid.value != null:
			return true
		return false
	func get_aid() -> int:
		return __aid.value
	func clear_aid() -> void:
		data[1].state = PB_SERVICE_STATE.UNFILLED
		__aid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_aid(value : int) -> void:
		__aid.value = value

	var __account: PBField
	func has_account() -> bool:
		if __account.value != null:
			return true
		return false
	func get_account() -> String:
		return __account.value
	func clear_account() -> void:
		data[3].state = PB_SERVICE_STATE.UNFILLED
		__account.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
	func set_account(value : String) -> void:
		__account.value = value

	var __create_timestamp_ms: PBField
	func has_create_timestamp_ms() -> bool:
		if __create_timestamp_ms.value != null:
			return true
		return false
	func get_create_timestamp_ms() -> int:
		return __create_timestamp_ms.value
	func clear_create_timestamp_ms() -> void:
		data[4].state = PB_SERVICE_STATE.UNFILLED
		__create_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
	func set_create_timestamp_ms(value : int) -> void:
		__create_timestamp_ms.value = value

	var __used_uuid: PBField
	func has_used_uuid() -> bool:
		if __used_uuid.value != null:
			return true
		return false
	func get_used_uuid() -> int:
		return __used_uuid.value
	func clear_used_uuid() -> void:
		data[6].state = PB_SERVICE_STATE.UNFILLED
		__used_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
	func set_used_uuid(value : int) -> void:
		__used_uuid.value = value

	var __asset_map: PBField
	func get_raw_asset_map():
		return __asset_map.value
	func get_asset_map():
		return PBPacker.construct_map(__asset_map.value)
	func clear_asset_map():
		data[10].state = PB_SERVICE_STATE.UNFILLED
		__asset_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_asset_map() -> AccountRecord.map_type_asset_map:
		var element = AccountRecord.map_type_asset_map.new()
		__asset_map.value.append(element)
		return element
	func add_asset_map(a_key, a_value) -> void:
		var idx = -1
		for i in range(__asset_map.value.size()):
			if __asset_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = AccountRecord.map_type_asset_map.new()
		element.set_key(a_key)
		element.set_value(a_value)
		if idx != -1:
			__asset_map.value[idx] = element
		else:
			__asset_map.value.append(element)

	var __character_record_list: PBField
	func get_character_record_list() -> Array[CharacterRecord]:
		return __character_record_list.value
	func clear_character_record_list() -> void:
		data[20].state = PB_SERVICE_STATE.UNFILLED
		__character_record_list.value.clear()
	func add_character_record_list() -> CharacterRecord:
		var element = CharacterRecord.new()
		__character_record_list.value.append(element)
		return element

	var __pet_warehouse_record_map: PBField
	func get_raw_pet_warehouse_record_map():
		return __pet_warehouse_record_map.value
	func get_pet_warehouse_record_map():
		return PBPacker.construct_map(__pet_warehouse_record_map.value)
	func clear_pet_warehouse_record_map():
		data[30].state = PB_SERVICE_STATE.UNFILLED
		__pet_warehouse_record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
	func add_empty_pet_warehouse_record_map() -> AccountRecord.map_type_pet_warehouse_record_map:
		var element = AccountRecord.map_type_pet_warehouse_record_map.new()
		__pet_warehouse_record_map.value.append(element)
		return element
	func add_pet_warehouse_record_map(a_key) -> PetRecord:
		var idx = -1
		for i in range(__pet_warehouse_record_map.value.size()):
			if __pet_warehouse_record_map.value[i].get_key() == a_key:
				idx = i
				break
		var element = AccountRecord.map_type_pet_warehouse_record_map.new()
		element.set_key(a_key)
		if idx != -1:
			__pet_warehouse_record_map.value[idx] = element
		else:
			__pet_warehouse_record_map.value.append(element)
		return element.new_value()

	class map_type_asset_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> int:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_value(value : int) -> void:
			__value.value = value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	class map_type_pet_warehouse_record_map:
		extends RefCounted
		func _init():
			var service

			__key = PBField.new("key", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
			__key.is_map_field = true
			service = PBServiceField.new()
			service.field = __key
			data[__key.tag] = service

			__value = PBField.new("value", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
			__value.is_map_field = true
			service = PBServiceField.new()
			service.field = __value
			service.func_ref = Callable(self, "new_value")
			data[__value.tag] = service

		var data = {}

		var __key: PBField
		func has_key() -> bool:
			if __key.value != null:
				return true
			return false
		func get_key() -> int:
			return __key.value
		func clear_key() -> void:
			data[1].state = PB_SERVICE_STATE.UNFILLED
			__key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
		func set_key(value : int) -> void:
			__key.value = value

		var __value: PBField
		func has_value() -> bool:
			if __value.value != null:
				return true
			return false
		func get_value() -> PetRecord:
			return __value.value
		func clear_value() -> void:
			data[2].state = PB_SERVICE_STATE.UNFILLED
			__value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
		func new_value() -> PetRecord:
			__value.value = PetRecord.new()
			return __value.value

		func _to_string() -> String:
			return PBPacker.message_to_string(data)

		func to_bytes() -> PackedByteArray:
			return PBPacker.pack_message(data)

		func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
			var cur_limit = bytes.size()
			if limit != -1:
				cur_limit = limit
			var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
			if result == cur_limit:
				if PBPacker.check_required(data):
					if limit == -1:
						return PB_ERR.NO_ERRORS
				else:
					return PB_ERR.REQUIRED_FIELDS
			elif limit == -1 && result > 0:
				return PB_ERR.PARSE_INCOMPLETE
			return result

	func _to_string() -> String:
		return PBPacker.message_to_string(data)

	func to_bytes() -> PackedByteArray:
		return PBPacker.pack_message(data)

	func from_bytes(bytes : PackedByteArray, offset : int = 0, limit : int = -1) -> int:
		var cur_limit = bytes.size()
		if limit != -1:
			cur_limit = limit
		var result = PBPacker.unpack_message(data, bytes, offset, cur_limit)
		if result == cur_limit:
			if PBPacker.check_required(data):
				if limit == -1:
					return PB_ERR.NO_ERRORS
			else:
				return PB_ERR.REQUIRED_FIELDS
		elif limit == -1 && result > 0:
			return PB_ERR.PARSE_INCOMPLETE
		return result

enum CharacterWeaponType {
	CharacterWeaponType_Unknow = 0,
	CharacterWeaponType_Unarmed = 1,
	CharacterWeaponType_Axe = 2,
	CharacterWeaponType_Bow = 3,
	CharacterWeaponType_Spear = 4,
	CharacterWeaponType_Stick = 5,
	CharacterWeaponType_Max = 6
}

################ USER DATA END #################

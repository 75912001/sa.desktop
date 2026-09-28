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


enum AssetID {
    AssetID_Unspecified = 0,
    AssetIDRange_Map_Start = 1,
    AssetIDRange_Map_Task_Start = 70000,
    AssetIDRange_Map_Task_End = 79999,
    AssetIDRange_Map_Test_Start = 80000,
    AssetIDRange_Map_Test_End = 89999,
    AssetIDRange_Map_Training_Start = 90000,
    AssetIDRange_Map_Training_End = 99999,
    AssetIDRange_Map_New_Start = 100000,
    AssetIDRange_Map_New_End = 200000,
    AssetIDRange_Map_End = 200000,
    AssetIDRange_Character_Start = 1000000,
    AssetIDRange_Character_End = 1999999,
    AssetIDRange_Item_Start = 3000000,
    AssetIDRange_Item_Synthesis_Start = 3090000,
    AssetIDRange_Item_Synthesis_End = 3099999,
    AssetIDRange_Item_Material_Start = 3100000,
    AssetIDRange_Item_Material_Basic_Start = 3100000,
    AssetIDRange_Item_Material_Basic_End = 3109999,
    AssetIDRange_Item_Material_End = 3199999,
    AssetIDRange_Item_Currency_Start = 3490000,
    AssetID_Currency_Stone = 3490000,
    AssetID_Currency_Silver = 3490001,
    AssetID_Currency_Gold = 3490002,
    AssetIDRange_Item_Currency_End = 3499999,
    AssetIDRange_Item_Equipment_Start = 3500000,
    AssetIDRange_Item_Equipment_Helmet_Start = 3500000,
    AssetIDRange_Item_Equipment_Helmet_End = 3509999,
    AssetIDRange_Item_Equipment_Chest_Start = 3510000,
    AssetIDRange_Item_Equipment_Chest_End = 3519999,
    AssetIDRange_Item_Equipment_Shield_Start = 3520000,
    AssetIDRange_Item_Equipment_Shield_End = 3529999,
    AssetIDRange_Item_Equipment_Gloves_Start = 3530000,
    AssetIDRange_Item_Equipment_Gloves_End = 3539999,
    AssetIDRange_Item_Equipment_Belt_Start = 3540000,
    AssetIDRange_Item_Equipment_Belt_End = 3549999,
    AssetIDRange_Item_Equipment_Boots_Start = 3550000,
    AssetIDRange_Item_Equipment_Boots_End = 3559999,
    AssetIDRange_Item_Equipment_Accessory_Start = 3600000,
    AssetIDRange_Item_Equipment_Accessory_Earring_Start = 3610000,
    AssetIDRange_Item_Equipment_Accessory_Earring_End = 3619999,
    AssetIDRange_Item_Equipment_Accessory_Amulet_Start = 3620000,
    AssetIDRange_Item_Equipment_Accessory_Amulet_End = 3629999,
    AssetIDRange_Item_Equipment_Accessory_Ring_Start = 3630000,
    AssetIDRange_Item_Equipment_Accessory_Ring_End = 3639999,
    AssetIDRange_Item_Equipment_Accessory_Musical_Start = 3640000,
    AssetIDRange_Item_Equipment_Accessory_Musical_End = 3649999,
    AssetIDRange_Item_Equipment_Accessory_Bracelet_Start = 3650000,
    AssetIDRange_Item_Equipment_Accessory_Bracelet_End = 3659999,
    AssetIDRange_Item_Equipment_Accessory_Necklace_Start = 3660000,
    AssetIDRange_Item_Equipment_Accessory_Necklace_End = 3669999,
    AssetIDRange_Item_Equipment_Accessory_End = 3699999,
    AssetIDRange_Item_Equipment_Weapon_Start = 3900000,
    AssetIDRange_Item_Equipment_Weapon_Claw_Start = 3900000,
    AssetIDRange_Item_Equipment_Weapon_Claw_End = 3909999,
    AssetIDRange_Item_Equipment_Weapon_Axe_Start = 3910000,
    AssetIDRange_Item_Equipment_Weapon_Axe_End = 3919999,
    AssetIDRange_Item_Equipment_Weapon_Staff_Start = 3920000,
    AssetIDRange_Item_Equipment_Weapon_Staff_End = 3929999,
    AssetIDRange_Item_Equipment_Weapon_Spear_Start = 3930000,
    AssetIDRange_Item_Equipment_Weapon_Spear_End = 3939999,
    AssetIDRange_Item_Equipment_Weapon_Bow_Start = 3940000,
    AssetIDRange_Item_Equipment_Weapon_Bow_End = 3949999,
    AssetIDRange_Item_Equipment_Weapon_Boomerang_Start = 3950000,
    AssetIDRange_Item_Equipment_Weapon_Boomerang_End = 3959999,
    AssetIDRange_Item_Equipment_Weapon_ThrowingAxe_Start = 3960000,
    AssetIDRange_Item_Equipment_Weapon_ThrowingAxe_End = 3969999,
    AssetIDRange_Item_Equipment_Weapon_ThrowingStone_Start = 3970000,
    AssetIDRange_Item_Equipment_Weapon_ThrowingStone_End = 3979999,
    AssetIDRange_Item_Equipment_Weapon_End = 3999999,
    AssetIDRange_Item_Equipment_End = 3999999,
    AssetIDRange_Item_End = 3999999,
    AssetIDRange_Pet_Start = 4000000,
    AssetIDRange_Pet_End = 4999999,
    AssetIDRange_Skill_Start = 8000000,
    AssetIDRange_Skill_End = 9999999
}

enum AssetElemental {
    AssetElemental_Unspecified = 0,
    AssetElemental_Earth = 1,
    AssetElemental_Water = 2,
    AssetElemental_Fire = 3,
    AssetElemental_Wind = 4,
    AssetElemental_Max = 5
}

enum AssetDirection {
    AssetDirection_Unspecified = 0,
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

class CharacterKey:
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

enum CharacterRebirthNameColor {
    CharacterRebirthNameColor_White = 0,
    CharacterRebirthNameColor_Yellow = 1,
    CharacterRebirthNameColor_Green = 2,
    CharacterRebirthNameColor_Blue = 3,
    CharacterRebirthNameColor_Red = 4,
    CharacterRebirthNameColor_Purple = 5,
    CharacterRebirthNameColor_Max = 6
}

enum Constants {
    Constants_Unspecified = 0,
    Constants_Level_Min = 1,
    Constants_Level_Max = 140,
    Constants_Elemental_Max_Active_Type_Count = 2,
    Constants_Elemental_Total_Point = 100,
    Constants_Character_Name_Max_Length = 12,
    Constants_Mail_Title_Max_Length = 30,
    Constants_Mail_Expire_Days = 365,
    Constants_Mail_Content_Max_Length = 500,
    Constants_Mail_System_Inbox_Max_Count = 1000
}

enum EquipmentType {
    EquipmentType_Unspecified = 0,
    EquipmentType_Accessory1 = 1,
    EquipmentType_Helmet = 2,
    EquipmentType_Accessory2 = 3,
    EquipmentType_Weapon = 4,
    EquipmentType_Chest = 5,
    EquipmentType_Shield = 6,
    EquipmentType_Gloves = 7,
    EquipmentType_Belt = 8,
    EquipmentType_Boots = 9,
    EquipmentType_Max = 10
}

enum AccessoryType {
    AccessoryType_Unspecified = 0,
    AccessoryType_Bracelet = 8,
    AccessoryType_Musical = 9,
    AccessoryType_Necklace = 10,
    AccessoryType_Ring = 11,
    AccessoryType_Earring = 13,
    AccessoryType_Amulet = 15,
    AccessoryType_Max = 16
}

class EquipmentRecord:
    extends RefCounted
    func _init():
        var service

        __uuid = PBField.new("uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __uuid
        data[__uuid.tag] = service

        __asset_id = PBField.new("asset_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __asset_id
        data[__asset_id.tag] = service

        var __record_base_map_default: Array = []
        __record_base_map = PBField.new("record_base_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 10, true, __record_base_map_default)
        service = PBServiceField.new()
        service.field = __record_base_map
        service.func_ref = Callable(self, "add_empty_record_base_map")
        data[__record_base_map.tag] = service

        var __record_modifier_map_default: Array = []
        __record_modifier_map = PBField.new("record_modifier_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 11, true, __record_modifier_map_default)
        service = PBServiceField.new()
        service.field = __record_modifier_map
        service.func_ref = Callable(self, "add_empty_record_modifier_map")
        data[__record_modifier_map.tag] = service

        __additional_skill_id = PBField.new("additional_skill_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 20, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __additional_skill_id
        data[__additional_skill_id.tag] = service

        __element_attribute = PBField.new("element_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 21, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __element_attribute
        service.func_ref = Callable(self, "new_element_attribute")
        data[__element_attribute.tag] = service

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

    var __asset_id: PBField
    func has_asset_id() -> bool:
        if __asset_id.value != null:
            return true
        return false
    func get_asset_id() -> int:
        return __asset_id.value
    func clear_asset_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __asset_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_asset_id(value : int) -> void:
        __asset_id.value = value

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

    var __record_modifier_map: PBField
    func get_raw_record_modifier_map():
        return __record_modifier_map.value
    func get_record_modifier_map():
        return PBPacker.construct_map(__record_modifier_map.value)
    func clear_record_modifier_map():
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __record_modifier_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_record_modifier_map() -> EquipmentRecord.map_type_record_modifier_map:
        var element = EquipmentRecord.map_type_record_modifier_map.new()
        __record_modifier_map.value.append(element)
        return element
    func add_record_modifier_map(a_key, a_value) -> void:
        var idx = -1
        for i in range(__record_modifier_map.value.size()):
            if __record_modifier_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = EquipmentRecord.map_type_record_modifier_map.new()
        element.set_key(a_key)
        element.set_value(a_value)
        if idx != -1:
            __record_modifier_map.value[idx] = element
        else:
            __record_modifier_map.value.append(element)

    var __additional_skill_id: PBField
    func has_additional_skill_id() -> bool:
        if __additional_skill_id.value != null:
            return true
        return false
    func get_additional_skill_id() -> int:
        return __additional_skill_id.value
    func clear_additional_skill_id() -> void:
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __additional_skill_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_additional_skill_id(value : int) -> void:
        __additional_skill_id.value = value

    var __element_attribute: PBField
    func has_element_attribute() -> bool:
        if __element_attribute.value != null:
            return true
        return false
    func get_element_attribute() -> EquipmentElementAttribute:
        return __element_attribute.value
    func clear_element_attribute() -> void:
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_element_attribute() -> EquipmentElementAttribute:
        __element_attribute.value = EquipmentElementAttribute.new()
        return __element_attribute.value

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

            __value = PBField.new("value", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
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
            __value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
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

    class map_type_record_modifier_map:
        extends RefCounted
        func _init():
            var service

            __key = PBField.new("key", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
            __key.is_map_field = true
            service = PBServiceField.new()
            service.field = __key
            data[__key.tag] = service

            __value = PBField.new("value", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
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
            __value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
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

class EquipmentElementAttribute:
    extends RefCounted
    func _init():
        var service

        __element = PBField.new("element", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __element
        data[__element.tag] = service

        __value = PBField.new("value", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __value
        data[__value.tag] = service

    var data = {}

    var __element: PBField
    func has_element() -> bool:
        if __element.value != null:
            return true
        return false
    func get_element():
        return __element.value
    func clear_element() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_element(value) -> void:
        __element.value = value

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

enum EquipmentRecordAttribute {
    EquipmentRecordAttribute_Unspecified = 0,
    EquipmentRecordAttribute_Attack = 1,
    EquipmentRecordAttribute_Defence = 2,
    EquipmentRecordAttribute_Quick = 3,
    EquipmentRecordAttribute_MaxHP = 4,
    EquipmentRecordAttribute_MaxMP = 5,
    EquipmentRecordAttribute_Luck = 6,
    EquipmentRecordAttribute_Charm = 7,
    EquipmentRecordAttribute_Avoid = 8,
    EquipmentRecordAttribute_Critical = 15,
    EquipmentRecordAttribute_Counter = 16,
    EquipmentRecordAttribute_DamageBonusPercent = 17,
    EquipmentRecordAttribute_CritDamageBonusPercent = 18,
    EquipmentRecordAttribute_PoisonResistance = 100,
    EquipmentRecordAttribute_ParalysisResistance = 101,
    EquipmentRecordAttribute_SleepResistance = 102,
    EquipmentRecordAttribute_StoneResistance = 103,
    EquipmentRecordAttribute_DrunkResistance = 104,
    EquipmentRecordAttribute_ConfusionResistance = 105
}

enum EquipmentRecordPrimary {
    EquipmentRecordPrimary_Unspecified = 0,
    EquipmentRecordPrimary_Slot = 1
}

enum EquipmentRecordSecondary {
    EquipmentRecordSecondary_Unspecified = 0,
    EquipmentRecordSecondary_Slot_Data = 1
}

class CharacterEquipmentRecord:
    extends RefCounted
    func _init():
        var service

        __accessory1 = PBField.new("accessory1", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __accessory1
        service.func_ref = Callable(self, "new_accessory1")
        data[__accessory1.tag] = service

        __helmet = PBField.new("helmet", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __helmet
        service.func_ref = Callable(self, "new_helmet")
        data[__helmet.tag] = service

        __accessory2 = PBField.new("accessory2", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __accessory2
        service.func_ref = Callable(self, "new_accessory2")
        data[__accessory2.tag] = service

        __weapon = PBField.new("weapon", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __weapon
        service.func_ref = Callable(self, "new_weapon")
        data[__weapon.tag] = service

        __chest = PBField.new("chest", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __chest
        service.func_ref = Callable(self, "new_chest")
        data[__chest.tag] = service

        __shield = PBField.new("shield", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __shield
        service.func_ref = Callable(self, "new_shield")
        data[__shield.tag] = service

        __gloves = PBField.new("gloves", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __gloves
        service.func_ref = Callable(self, "new_gloves")
        data[__gloves.tag] = service

        __belt = PBField.new("belt", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __belt
        service.func_ref = Callable(self, "new_belt")
        data[__belt.tag] = service

        __boots = PBField.new("boots", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 9, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __boots
        service.func_ref = Callable(self, "new_boots")
        data[__boots.tag] = service

    var data = {}

    var __accessory1: PBField
    func has_accessory1() -> bool:
        if __accessory1.value != null:
            return true
        return false
    func get_accessory1() -> EquipmentRecord:
        return __accessory1.value
    func clear_accessory1() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __accessory1.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_accessory1() -> EquipmentRecord:
        __accessory1.value = EquipmentRecord.new()
        return __accessory1.value

    var __helmet: PBField
    func has_helmet() -> bool:
        if __helmet.value != null:
            return true
        return false
    func get_helmet() -> EquipmentRecord:
        return __helmet.value
    func clear_helmet() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __helmet.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_helmet() -> EquipmentRecord:
        __helmet.value = EquipmentRecord.new()
        return __helmet.value

    var __accessory2: PBField
    func has_accessory2() -> bool:
        if __accessory2.value != null:
            return true
        return false
    func get_accessory2() -> EquipmentRecord:
        return __accessory2.value
    func clear_accessory2() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __accessory2.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_accessory2() -> EquipmentRecord:
        __accessory2.value = EquipmentRecord.new()
        return __accessory2.value

    var __weapon: PBField
    func has_weapon() -> bool:
        if __weapon.value != null:
            return true
        return false
    func get_weapon() -> EquipmentRecord:
        return __weapon.value
    func clear_weapon() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __weapon.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_weapon() -> EquipmentRecord:
        __weapon.value = EquipmentRecord.new()
        return __weapon.value

    var __chest: PBField
    func has_chest() -> bool:
        if __chest.value != null:
            return true
        return false
    func get_chest() -> EquipmentRecord:
        return __chest.value
    func clear_chest() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __chest.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_chest() -> EquipmentRecord:
        __chest.value = EquipmentRecord.new()
        return __chest.value

    var __shield: PBField
    func has_shield() -> bool:
        if __shield.value != null:
            return true
        return false
    func get_shield() -> EquipmentRecord:
        return __shield.value
    func clear_shield() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __shield.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_shield() -> EquipmentRecord:
        __shield.value = EquipmentRecord.new()
        return __shield.value

    var __gloves: PBField
    func has_gloves() -> bool:
        if __gloves.value != null:
            return true
        return false
    func get_gloves() -> EquipmentRecord:
        return __gloves.value
    func clear_gloves() -> void:
        data[7].state = PB_SERVICE_STATE.UNFILLED
        __gloves.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_gloves() -> EquipmentRecord:
        __gloves.value = EquipmentRecord.new()
        return __gloves.value

    var __belt: PBField
    func has_belt() -> bool:
        if __belt.value != null:
            return true
        return false
    func get_belt() -> EquipmentRecord:
        return __belt.value
    func clear_belt() -> void:
        data[8].state = PB_SERVICE_STATE.UNFILLED
        __belt.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_belt() -> EquipmentRecord:
        __belt.value = EquipmentRecord.new()
        return __belt.value

    var __boots: PBField
    func has_boots() -> bool:
        if __boots.value != null:
            return true
        return false
    func get_boots() -> EquipmentRecord:
        return __boots.value
    func clear_boots() -> void:
        data[9].state = PB_SERVICE_STATE.UNFILLED
        __boots.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_boots() -> EquipmentRecord:
        __boots.value = EquipmentRecord.new()
        return __boots.value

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

enum CharacterAction {
    CharacterAction_Unspecified = 0,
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

enum CharacterAttributeType {
    CharacterAttributeType_Unspecified = 0,
    CharacterAttributeType_Vitality = 1,
    CharacterAttributeType_Strength = 2,
    CharacterAttributeType_Toughness = 3,
    CharacterAttributeType_Dexterity = 4
}

enum CharacterProfession {
    CharacterProfession_None = 0,
    CharacterProfession_Fighter = 1,
    CharacterProfession_Wizard = 2,
    CharacterProfession_Hunter = 3
}

enum CharacterLimit {
    CharacterLimit_Unspecified = 0,
    CharacterLimit_CreateAttributeTotalPoint = 20,
    CharacterLimit_MaxItemBagCount = 30,
    CharacterLimit_MagicPointMax = 100,
    CharacterLimit_MaxDuelPoint = 100000000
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

class CharacterEffectiveAttribute:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __elemental = PBField.new("elemental", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __elemental
        service.func_ref = Callable(self, "new_elemental")
        data[__elemental.tag] = service

        __weapon_type = PBField.new("weapon_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __weapon_type
        data[__weapon_type.tag] = service

        __attack = PBField.new("attack", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 100, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __attack
        data[__attack.tag] = service

        __defense = PBField.new("defense", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 101, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __defense
        data[__defense.tag] = service

        __agility = PBField.new("agility", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 102, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __agility
        data[__agility.tag] = service

        __max_hp = PBField.new("max_hp", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 103, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __max_hp
        data[__max_hp.tag] = service

        __max_mp = PBField.new("max_mp", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 104, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __max_mp
        data[__max_mp.tag] = service

        __effective_luck = PBField.new("effective_luck", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 105, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __effective_luck
        data[__effective_luck.tag] = service

        __effective_charm = PBField.new("effective_charm", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 106, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __effective_charm
        data[__effective_charm.tag] = service

        __effective_avoid = PBField.new("effective_avoid", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 107, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __effective_avoid
        data[__effective_avoid.tag] = service

        __critical_modifier = PBField.new("critical_modifier", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 108, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __critical_modifier
        data[__critical_modifier.tag] = service

        __counter_modifier = PBField.new("counter_modifier", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 109, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __counter_modifier
        data[__counter_modifier.tag] = service

        __damage_bonus_percent = PBField.new("damage_bonus_percent", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 110, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __damage_bonus_percent
        data[__damage_bonus_percent.tag] = service

        __crit_damage_bonus_percent = PBField.new("crit_damage_bonus_percent", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 111, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __crit_damage_bonus_percent
        data[__crit_damage_bonus_percent.tag] = service

        __paralysis_resistance_modifier = PBField.new("paralysis_resistance_modifier", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 201, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __paralysis_resistance_modifier
        data[__paralysis_resistance_modifier.tag] = service

        __sleep_resistance_modifier = PBField.new("sleep_resistance_modifier", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 202, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __sleep_resistance_modifier
        data[__sleep_resistance_modifier.tag] = service

        __stone_resistance_modifier = PBField.new("stone_resistance_modifier", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 203, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __stone_resistance_modifier
        data[__stone_resistance_modifier.tag] = service

        __drunk_resistance_modifier = PBField.new("drunk_resistance_modifier", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 204, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __drunk_resistance_modifier
        data[__drunk_resistance_modifier.tag] = service

        __confusion_resistance_modifier = PBField.new("confusion_resistance_modifier", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 205, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __confusion_resistance_modifier
        data[__confusion_resistance_modifier.tag] = service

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

    var __elemental: PBField
    func has_elemental() -> bool:
        if __elemental.value != null:
            return true
        return false
    func get_elemental() -> ElementalPoints:
        return __elemental.value
    func clear_elemental() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __elemental.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_elemental() -> ElementalPoints:
        __elemental.value = ElementalPoints.new()
        return __elemental.value

    var __weapon_type: PBField
    func has_weapon_type() -> bool:
        if __weapon_type.value != null:
            return true
        return false
    func get_weapon_type():
        return __weapon_type.value
    func clear_weapon_type() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __weapon_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_weapon_type(value) -> void:
        __weapon_type.value = value

    var __attack: PBField
    func has_attack() -> bool:
        if __attack.value != null:
            return true
        return false
    func get_attack() -> int:
        return __attack.value
    func clear_attack() -> void:
        data[100].state = PB_SERVICE_STATE.UNFILLED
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
        data[101].state = PB_SERVICE_STATE.UNFILLED
        __defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[102].state = PB_SERVICE_STATE.UNFILLED
        __agility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_agility(value : int) -> void:
        __agility.value = value

    var __max_hp: PBField
    func has_max_hp() -> bool:
        if __max_hp.value != null:
            return true
        return false
    func get_max_hp() -> int:
        return __max_hp.value
    func clear_max_hp() -> void:
        data[103].state = PB_SERVICE_STATE.UNFILLED
        __max_hp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_max_hp(value : int) -> void:
        __max_hp.value = value

    var __max_mp: PBField
    func has_max_mp() -> bool:
        if __max_mp.value != null:
            return true
        return false
    func get_max_mp() -> int:
        return __max_mp.value
    func clear_max_mp() -> void:
        data[104].state = PB_SERVICE_STATE.UNFILLED
        __max_mp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_max_mp(value : int) -> void:
        __max_mp.value = value

    var __effective_luck: PBField
    func has_effective_luck() -> bool:
        if __effective_luck.value != null:
            return true
        return false
    func get_effective_luck() -> int:
        return __effective_luck.value
    func clear_effective_luck() -> void:
        data[105].state = PB_SERVICE_STATE.UNFILLED
        __effective_luck.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_effective_luck(value : int) -> void:
        __effective_luck.value = value

    var __effective_charm: PBField
    func has_effective_charm() -> bool:
        if __effective_charm.value != null:
            return true
        return false
    func get_effective_charm() -> int:
        return __effective_charm.value
    func clear_effective_charm() -> void:
        data[106].state = PB_SERVICE_STATE.UNFILLED
        __effective_charm.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_effective_charm(value : int) -> void:
        __effective_charm.value = value

    var __effective_avoid: PBField
    func has_effective_avoid() -> bool:
        if __effective_avoid.value != null:
            return true
        return false
    func get_effective_avoid() -> int:
        return __effective_avoid.value
    func clear_effective_avoid() -> void:
        data[107].state = PB_SERVICE_STATE.UNFILLED
        __effective_avoid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_effective_avoid(value : int) -> void:
        __effective_avoid.value = value

    var __critical_modifier: PBField
    func has_critical_modifier() -> bool:
        if __critical_modifier.value != null:
            return true
        return false
    func get_critical_modifier() -> int:
        return __critical_modifier.value
    func clear_critical_modifier() -> void:
        data[108].state = PB_SERVICE_STATE.UNFILLED
        __critical_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_critical_modifier(value : int) -> void:
        __critical_modifier.value = value

    var __counter_modifier: PBField
    func has_counter_modifier() -> bool:
        if __counter_modifier.value != null:
            return true
        return false
    func get_counter_modifier() -> int:
        return __counter_modifier.value
    func clear_counter_modifier() -> void:
        data[109].state = PB_SERVICE_STATE.UNFILLED
        __counter_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_counter_modifier(value : int) -> void:
        __counter_modifier.value = value

    var __damage_bonus_percent: PBField
    func has_damage_bonus_percent() -> bool:
        if __damage_bonus_percent.value != null:
            return true
        return false
    func get_damage_bonus_percent() -> int:
        return __damage_bonus_percent.value
    func clear_damage_bonus_percent() -> void:
        data[110].state = PB_SERVICE_STATE.UNFILLED
        __damage_bonus_percent.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_damage_bonus_percent(value : int) -> void:
        __damage_bonus_percent.value = value

    var __crit_damage_bonus_percent: PBField
    func has_crit_damage_bonus_percent() -> bool:
        if __crit_damage_bonus_percent.value != null:
            return true
        return false
    func get_crit_damage_bonus_percent() -> int:
        return __crit_damage_bonus_percent.value
    func clear_crit_damage_bonus_percent() -> void:
        data[111].state = PB_SERVICE_STATE.UNFILLED
        __crit_damage_bonus_percent.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_crit_damage_bonus_percent(value : int) -> void:
        __crit_damage_bonus_percent.value = value

    var __paralysis_resistance_modifier: PBField
    func has_paralysis_resistance_modifier() -> bool:
        if __paralysis_resistance_modifier.value != null:
            return true
        return false
    func get_paralysis_resistance_modifier() -> int:
        return __paralysis_resistance_modifier.value
    func clear_paralysis_resistance_modifier() -> void:
        data[201].state = PB_SERVICE_STATE.UNFILLED
        __paralysis_resistance_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_paralysis_resistance_modifier(value : int) -> void:
        __paralysis_resistance_modifier.value = value

    var __sleep_resistance_modifier: PBField
    func has_sleep_resistance_modifier() -> bool:
        if __sleep_resistance_modifier.value != null:
            return true
        return false
    func get_sleep_resistance_modifier() -> int:
        return __sleep_resistance_modifier.value
    func clear_sleep_resistance_modifier() -> void:
        data[202].state = PB_SERVICE_STATE.UNFILLED
        __sleep_resistance_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_sleep_resistance_modifier(value : int) -> void:
        __sleep_resistance_modifier.value = value

    var __stone_resistance_modifier: PBField
    func has_stone_resistance_modifier() -> bool:
        if __stone_resistance_modifier.value != null:
            return true
        return false
    func get_stone_resistance_modifier() -> int:
        return __stone_resistance_modifier.value
    func clear_stone_resistance_modifier() -> void:
        data[203].state = PB_SERVICE_STATE.UNFILLED
        __stone_resistance_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_stone_resistance_modifier(value : int) -> void:
        __stone_resistance_modifier.value = value

    var __drunk_resistance_modifier: PBField
    func has_drunk_resistance_modifier() -> bool:
        if __drunk_resistance_modifier.value != null:
            return true
        return false
    func get_drunk_resistance_modifier() -> int:
        return __drunk_resistance_modifier.value
    func clear_drunk_resistance_modifier() -> void:
        data[204].state = PB_SERVICE_STATE.UNFILLED
        __drunk_resistance_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_drunk_resistance_modifier(value : int) -> void:
        __drunk_resistance_modifier.value = value

    var __confusion_resistance_modifier: PBField
    func has_confusion_resistance_modifier() -> bool:
        if __confusion_resistance_modifier.value != null:
            return true
        return false
    func get_confusion_resistance_modifier() -> int:
        return __confusion_resistance_modifier.value
    func clear_confusion_resistance_modifier() -> void:
        data[205].state = PB_SERVICE_STATE.UNFILLED
        __confusion_resistance_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_confusion_resistance_modifier(value : int) -> void:
        __confusion_resistance_modifier.value = value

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

class CharacterBaseRecord:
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

        __elemental = PBField.new("elemental", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 30, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __elemental
        service.func_ref = Callable(self, "new_elemental")
        data[__elemental.tag] = service

        __available_point = PBField.new("available_point", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 9, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __available_point
        data[__available_point.tag] = service

        __attribute = PBField.new("attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 31, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __attribute
        service.func_ref = Callable(self, "new_attribute")
        data[__attribute.tag] = service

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

        __luck_state = PBField.new("luck_state", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 19, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __luck_state
        service.func_ref = Callable(self, "new_luck_state")
        data[__luck_state.tag] = service

        __reputation = PBField.new("reputation", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 20, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __reputation
        data[__reputation.tag] = service

        __duel_point = PBField.new("duel_point", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 21, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __duel_point
        data[__duel_point.tag] = service

        __charm = PBField.new("charm", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 22, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __charm
        data[__charm.tag] = service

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

    var __elemental: PBField
    func has_elemental() -> bool:
        if __elemental.value != null:
            return true
        return false
    func get_elemental() -> ElementalPoints:
        return __elemental.value
    func clear_elemental() -> void:
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __elemental.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_elemental() -> ElementalPoints:
        __elemental.value = ElementalPoints.new()
        return __elemental.value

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

    var __attribute: PBField
    func has_attribute() -> bool:
        if __attribute.value != null:
            return true
        return false
    func get_attribute() -> CharacterAttributePoints:
        return __attribute.value
    func clear_attribute() -> void:
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_attribute() -> CharacterAttributePoints:
        __attribute.value = CharacterAttributePoints.new()
        return __attribute.value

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

    var __reputation: PBField
    func has_reputation() -> bool:
        if __reputation.value != null:
            return true
        return false
    func get_reputation() -> int:
        return __reputation.value
    func clear_reputation() -> void:
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reputation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_reputation(value : int) -> void:
        __reputation.value = value

    var __duel_point: PBField
    func has_duel_point() -> bool:
        if __duel_point.value != null:
            return true
        return false
    func get_duel_point() -> int:
        return __duel_point.value
    func clear_duel_point() -> void:
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __duel_point.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_duel_point(value : int) -> void:
        __duel_point.value = value

    var __charm: PBField
    func has_charm() -> bool:
        if __charm.value != null:
            return true
        return false
    func get_charm() -> int:
        return __charm.value
    func clear_charm() -> void:
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __charm.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_charm(value : int) -> void:
        __charm.value = value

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

        __base = PBField.new("base", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __base
        service.func_ref = Callable(self, "new_base")
        data[__base.tag] = service

        var __asset_count_map_default: Array = []
        __asset_count_map = PBField.new("asset_count_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 20, true, __asset_count_map_default)
        service = PBServiceField.new()
        service.field = __asset_count_map
        service.func_ref = Callable(self, "add_empty_asset_count_map")
        data[__asset_count_map.tag] = service

        __item_bag = PBField.new("item_bag", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 30, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_bag
        service.func_ref = Callable(self, "new_item_bag")
        data[__item_bag.tag] = service

        __equipment = PBField.new("equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 40, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __equipment
        service.func_ref = Callable(self, "new_equipment")
        data[__equipment.tag] = service

        var __pet_record_list_default: Array[PetRecord] = []
        __pet_record_list = PBField.new("pet_record_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2000, true, __pet_record_list_default)
        service = PBServiceField.new()
        service.field = __pet_record_list
        service.func_ref = Callable(self, "add_pet_record_list")
        data[__pet_record_list.tag] = service

        var __task_record_map_default: Array = []
        __task_record_map = PBField.new("task_record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 3000, true, __task_record_map_default)
        service = PBServiceField.new()
        service.field = __task_record_map
        service.func_ref = Callable(self, "add_empty_task_record_map")
        data[__task_record_map.tag] = service

    var data = {}

    var __base: PBField
    func has_base() -> bool:
        if __base.value != null:
            return true
        return false
    func get_base() -> CharacterBaseRecord:
        return __base.value
    func clear_base() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __base.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_base() -> CharacterBaseRecord:
        __base.value = CharacterBaseRecord.new()
        return __base.value

    var __asset_count_map: PBField
    func get_raw_asset_count_map():
        return __asset_count_map.value
    func get_asset_count_map():
        return PBPacker.construct_map(__asset_count_map.value)
    func clear_asset_count_map():
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __asset_count_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_asset_count_map() -> CharacterRecord.map_type_asset_count_map:
        var element = CharacterRecord.map_type_asset_count_map.new()
        __asset_count_map.value.append(element)
        return element
    func add_asset_count_map(a_key, a_value) -> void:
        var idx = -1
        for i in range(__asset_count_map.value.size()):
            if __asset_count_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = CharacterRecord.map_type_asset_count_map.new()
        element.set_key(a_key)
        element.set_value(a_value)
        if idx != -1:
            __asset_count_map.value[idx] = element
        else:
            __asset_count_map.value.append(element)

    var __item_bag: PBField
    func has_item_bag() -> bool:
        if __item_bag.value != null:
            return true
        return false
    func get_item_bag() -> ItemContainerRecord:
        return __item_bag.value
    func clear_item_bag() -> void:
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __item_bag.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_bag() -> ItemContainerRecord:
        __item_bag.value = ItemContainerRecord.new()
        return __item_bag.value

    var __equipment: PBField
    func has_equipment() -> bool:
        if __equipment.value != null:
            return true
        return false
    func get_equipment() -> CharacterEquipmentRecord:
        return __equipment.value
    func clear_equipment() -> void:
        data[40].state = PB_SERVICE_STATE.UNFILLED
        __equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_equipment() -> CharacterEquipmentRecord:
        __equipment.value = CharacterEquipmentRecord.new()
        return __equipment.value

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

    var __task_record_map: PBField
    func get_raw_task_record_map():
        return __task_record_map.value
    func get_task_record_map():
        return PBPacker.construct_map(__task_record_map.value)
    func clear_task_record_map():
        data[3000].state = PB_SERVICE_STATE.UNFILLED
        __task_record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_task_record_map() -> CharacterRecord.map_type_task_record_map:
        var element = CharacterRecord.map_type_task_record_map.new()
        __task_record_map.value.append(element)
        return element
    func add_task_record_map(a_key) -> CharacterTaskRecord:
        var idx = -1
        for i in range(__task_record_map.value.size()):
            if __task_record_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = CharacterRecord.map_type_task_record_map.new()
        element.set_key(a_key)
        if idx != -1:
            __task_record_map.value[idx] = element
        else:
            __task_record_map.value.append(element)
        return element.new_value()

    class map_type_asset_count_map:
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

    class map_type_task_record_map:
        extends RefCounted
        func _init():
            var service

            __key = PBField.new("key", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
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
            __key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
        func set_key(value : int) -> void:
            __key.value = value

        var __value: PBField
        func has_value() -> bool:
            if __value.value != null:
                return true
            return false
        func get_value() -> CharacterTaskRecord:
            return __value.value
        func clear_value() -> void:
            data[2].state = PB_SERVICE_STATE.UNFILLED
            __value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        func new_value() -> CharacterTaskRecord:
            __value.value = CharacterTaskRecord.new()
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

        __character_record = PBField.new("character_record", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __character_record
        service.func_ref = Callable(self, "new_character_record")
        data[__character_record.tag] = service

    var data = {}

    var __character_record: PBField
    func has_character_record() -> bool:
        if __character_record.value != null:
            return true
        return false
    func get_character_record() -> CharacterRecord:
        return __character_record.value
    func clear_character_record() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __character_record.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_character_record() -> CharacterRecord:
        __character_record.value = CharacterRecord.new()
        return __character_record.value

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

        __effective_attribute = PBField.new("effective_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __effective_attribute
        service.func_ref = Callable(self, "new_effective_attribute")
        data[__effective_attribute.tag] = service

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

    var __effective_attribute: PBField
    func has_effective_attribute() -> bool:
        if __effective_attribute.value != null:
            return true
        return false
    func get_effective_attribute() -> CharacterEffectiveAttribute:
        return __effective_attribute.value
    func clear_effective_attribute() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __effective_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_effective_attribute() -> CharacterEffectiveAttribute:
        __effective_attribute.value = CharacterEffectiveAttribute.new()
        return __effective_attribute.value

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

class CharacterNotify:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __base_changed = PBField.new("base_changed", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __base_changed
        service.func_ref = Callable(self, "new_base_changed")
        data[__base_changed.tag] = service

        __item_changed = PBField.new("item_changed", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_changed
        service.func_ref = Callable(self, "new_item_changed")
        data[__item_changed.tag] = service

        __container_changed = PBField.new("container_changed", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __container_changed
        service.func_ref = Callable(self, "new_container_changed")
        data[__container_changed.tag] = service

        __system_mail_changed = PBField.new("system_mail_changed", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __system_mail_changed
        service.func_ref = Callable(self, "new_system_mail_changed")
        data[__system_mail_changed.tag] = service

        __pet_changed = PBField.new("pet_changed", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 14, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __pet_changed
        service.func_ref = Callable(self, "new_pet_changed")
        data[__pet_changed.tag] = service

        __equipment_changed = PBField.new("equipment_changed", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 15, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __equipment_changed
        service.func_ref = Callable(self, "new_equipment_changed")
        data[__equipment_changed.tag] = service

    var data = {}

    enum ChangeCase {
        CHANGE_NOT_SET = 0,
        BASE_CHANGED = 10,
        ITEM_CHANGED = 11,
        CONTAINER_CHANGED = 12,
        SYSTEM_MAIL_CHANGED = 13,
        PET_CHANGED = 14,
        EQUIPMENT_CHANGED = 15,
    }
    var _change_case: int = 0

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

    var __base_changed: PBField
    func has_base_changed() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_base_changed() -> CharacterBaseChanged:
        return __base_changed.value
    func clear_base_changed() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __base_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_base_changed() -> CharacterBaseChanged:
        data[10].state = PB_SERVICE_STATE.FILLED
        _change_case = 10
        __item_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __container_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __system_mail_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __pet_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __base_changed.value = CharacterBaseChanged.new()
        return __base_changed.value

    var __item_changed: PBField
    func has_item_changed() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_item_changed() -> CharacterItemChanged:
        return __item_changed.value
    func clear_item_changed() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __item_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_changed() -> CharacterItemChanged:
        __base_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _change_case = 11
        __container_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __system_mail_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __pet_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __item_changed.value = CharacterItemChanged.new()
        return __item_changed.value

    var __container_changed: PBField
    func has_container_changed() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_container_changed() -> CharacterContainerChanged:
        return __container_changed.value
    func clear_container_changed() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __container_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_container_changed() -> CharacterContainerChanged:
        __base_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __item_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _change_case = 12
        __system_mail_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __pet_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __container_changed.value = CharacterContainerChanged.new()
        return __container_changed.value

    var __system_mail_changed: PBField
    func has_system_mail_changed() -> bool:
        return data[13].state == PB_SERVICE_STATE.FILLED
    func get_system_mail_changed() -> CharacterSystemMailChanged:
        return __system_mail_changed.value
    func clear_system_mail_changed() -> void:
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __system_mail_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_system_mail_changed() -> CharacterSystemMailChanged:
        __base_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __item_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __container_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        data[13].state = PB_SERVICE_STATE.FILLED
        _change_case = 13
        __pet_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __system_mail_changed.value = CharacterSystemMailChanged.new()
        return __system_mail_changed.value

    var __pet_changed: PBField
    func has_pet_changed() -> bool:
        return data[14].state == PB_SERVICE_STATE.FILLED
    func get_pet_changed() -> CharacterPetChanged:
        return __pet_changed.value
    func clear_pet_changed() -> void:
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __pet_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_pet_changed() -> CharacterPetChanged:
        __base_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __item_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __container_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __system_mail_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        data[14].state = PB_SERVICE_STATE.FILLED
        _change_case = 14
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __pet_changed.value = CharacterPetChanged.new()
        return __pet_changed.value

    var __equipment_changed: PBField
    func has_equipment_changed() -> bool:
        return data[15].state == PB_SERVICE_STATE.FILLED
    func get_equipment_changed() -> CharacterEquipmentChanged:
        return __equipment_changed.value
    func clear_equipment_changed() -> void:
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_equipment_changed() -> CharacterEquipmentChanged:
        __base_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __item_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __container_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __system_mail_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __pet_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        data[15].state = PB_SERVICE_STATE.FILLED
        _change_case = 15
        __equipment_changed.value = CharacterEquipmentChanged.new()
        return __equipment_changed.value

    func get_change_case() -> int:
        return _change_case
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

class CharacterBaseChanged:
    extends RefCounted
    func _init():
        var service

        __character_base_record = PBField.new("character_base_record", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __character_base_record
        service.func_ref = Callable(self, "new_character_base_record")
        data[__character_base_record.tag] = service

        __effective_attribute = PBField.new("effective_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __effective_attribute
        service.func_ref = Callable(self, "new_effective_attribute")
        data[__effective_attribute.tag] = service

    var data = {}

    var __character_base_record: PBField
    func has_character_base_record() -> bool:
        if __character_base_record.value != null:
            return true
        return false
    func get_character_base_record() -> CharacterBaseRecord:
        return __character_base_record.value
    func clear_character_base_record() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __character_base_record.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_character_base_record() -> CharacterBaseRecord:
        __character_base_record.value = CharacterBaseRecord.new()
        return __character_base_record.value

    var __effective_attribute: PBField
    func has_effective_attribute() -> bool:
        if __effective_attribute.value != null:
            return true
        return false
    func get_effective_attribute() -> CharacterEffectiveAttribute:
        return __effective_attribute.value
    func clear_effective_attribute() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __effective_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_effective_attribute() -> CharacterEffectiveAttribute:
        __effective_attribute.value = CharacterEffectiveAttribute.new()
        return __effective_attribute.value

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

class CharacterEquipmentChanged:
    extends RefCounted
    func _init():
        var service

        __item_bag = PBField.new("item_bag", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_bag
        service.func_ref = Callable(self, "new_item_bag")
        data[__item_bag.tag] = service

        __equipment = PBField.new("equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __equipment
        service.func_ref = Callable(self, "new_equipment")
        data[__equipment.tag] = service

        __effective_attribute = PBField.new("effective_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __effective_attribute
        service.func_ref = Callable(self, "new_effective_attribute")
        data[__effective_attribute.tag] = service

    var data = {}

    var __item_bag: PBField
    func has_item_bag() -> bool:
        if __item_bag.value != null:
            return true
        return false
    func get_item_bag() -> ItemContainerRecord:
        return __item_bag.value
    func clear_item_bag() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_bag.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_bag() -> ItemContainerRecord:
        __item_bag.value = ItemContainerRecord.new()
        return __item_bag.value

    var __equipment: PBField
    func has_equipment() -> bool:
        if __equipment.value != null:
            return true
        return false
    func get_equipment() -> CharacterEquipmentRecord:
        return __equipment.value
    func clear_equipment() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_equipment() -> CharacterEquipmentRecord:
        __equipment.value = CharacterEquipmentRecord.new()
        return __equipment.value

    var __effective_attribute: PBField
    func has_effective_attribute() -> bool:
        if __effective_attribute.value != null:
            return true
        return false
    func get_effective_attribute() -> CharacterEffectiveAttribute:
        return __effective_attribute.value
    func clear_effective_attribute() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __effective_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_effective_attribute() -> CharacterEffectiveAttribute:
        __effective_attribute.value = CharacterEffectiveAttribute.new()
        return __effective_attribute.value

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

class CharacterSettingSetReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __team_enabled = PBField.new("team_enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __team_enabled
        data[__team_enabled.tag] = service

        __duel_enabled = PBField.new("duel_enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __duel_enabled
        data[__duel_enabled.tag] = service

    var data = {}

    enum ActionCase {
        ACTION_NOT_SET = 0,
        TEAM_ENABLED = 2,
        DUEL_ENABLED = 3,
    }
    var _action_case: int = 0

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

    var __team_enabled: PBField
    func has_team_enabled() -> bool:
        return data[2].state == PB_SERVICE_STATE.FILLED
    func get_team_enabled() -> bool:
        return __team_enabled.value
    func clear_team_enabled() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        _action_case = 0
        __team_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_team_enabled(value : bool) -> void:
        data[2].state = PB_SERVICE_STATE.FILLED
        _action_case = 2
        __duel_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __team_enabled.value = value

    var __duel_enabled: PBField
    func has_duel_enabled() -> bool:
        return data[3].state == PB_SERVICE_STATE.FILLED
    func get_duel_enabled() -> bool:
        return __duel_enabled.value
    func clear_duel_enabled() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        _action_case = 0
        __duel_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_duel_enabled(value : bool) -> void:
        __team_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
        data[2].state = PB_SERVICE_STATE.UNFILLED
        data[3].state = PB_SERVICE_STATE.FILLED
        _action_case = 3
        __duel_enabled.value = value

    func get_action_case() -> int:
        return _action_case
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

class CharacterSettingSetRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __team_enabled = PBField.new("team_enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __team_enabled
        data[__team_enabled.tag] = service

        __duel_enabled = PBField.new("duel_enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __duel_enabled
        data[__duel_enabled.tag] = service

    var data = {}

    enum ActionCase {
        ACTION_NOT_SET = 0,
        TEAM_ENABLED = 2,
        DUEL_ENABLED = 3,
    }
    var _action_case: int = 0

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

    var __team_enabled: PBField
    func has_team_enabled() -> bool:
        return data[2].state == PB_SERVICE_STATE.FILLED
    func get_team_enabled() -> bool:
        return __team_enabled.value
    func clear_team_enabled() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        _action_case = 0
        __team_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_team_enabled(value : bool) -> void:
        data[2].state = PB_SERVICE_STATE.FILLED
        _action_case = 2
        __duel_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __team_enabled.value = value

    var __duel_enabled: PBField
    func has_duel_enabled() -> bool:
        return data[3].state == PB_SERVICE_STATE.FILLED
    func get_duel_enabled() -> bool:
        return __duel_enabled.value
    func clear_duel_enabled() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        _action_case = 0
        __duel_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_duel_enabled(value : bool) -> void:
        __team_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
        data[2].state = PB_SERVICE_STATE.UNFILLED
        data[3].state = PB_SERVICE_STATE.FILLED
        _action_case = 3
        __duel_enabled.value = value

    func get_action_case() -> int:
        return _action_case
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

class CharacterAttributeAddReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __attribute_type = PBField.new("attribute_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __attribute_type
        data[__attribute_type.tag] = service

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

    var __attribute_type: PBField
    func has_attribute_type() -> bool:
        if __attribute_type.value != null:
            return true
        return false
    func get_attribute_type():
        return __attribute_type.value
    func clear_attribute_type() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __attribute_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_attribute_type(value) -> void:
        __attribute_type.value = value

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

class CharacterAttributeAddRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __attribute_type = PBField.new("attribute_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __attribute_type
        data[__attribute_type.tag] = service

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

    var __attribute_type: PBField
    func has_attribute_type() -> bool:
        if __attribute_type.value != null:
            return true
        return false
    func get_attribute_type():
        return __attribute_type.value
    func clear_attribute_type() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __attribute_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_attribute_type(value) -> void:
        __attribute_type.value = value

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

class CharacterAttributeResetReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __character_attribute = PBField.new("character_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __character_attribute
        service.func_ref = Callable(self, "new_character_attribute")
        data[__character_attribute.tag] = service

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

    var __character_attribute: PBField
    func has_character_attribute() -> bool:
        if __character_attribute.value != null:
            return true
        return false
    func get_character_attribute() -> CharacterAttributePoints:
        return __character_attribute.value
    func clear_character_attribute() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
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

class CharacterAttributeResetRes:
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

enum CharacterWeaponType {
    CharacterWeaponType_Unspecified = 0,
    CharacterWeaponType_Unarmed = 1,
    CharacterWeaponType_Axe = 2,
    CharacterWeaponType_Bow = 3,
    CharacterWeaponType_Spear = 4,
    CharacterWeaponType_Stick = 5,
    CharacterWeaponType_Claw = 6,
    CharacterWeaponType_Boomerang = 7,
    CharacterWeaponType_ThrowingAxe = 8,
    CharacterWeaponType_ThrowingStone = 9,
    CharacterWeaponType_Max = 10
}

class ItemElement:
    extends RefCounted
    func _init():
        var service

        __asset_id = PBField.new("asset_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __asset_id
        data[__asset_id.tag] = service

        __count = PBField.new("count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __count
        data[__count.tag] = service

    var data = {}

    var __asset_id: PBField
    func has_asset_id() -> bool:
        if __asset_id.value != null:
            return true
        return false
    func get_asset_id() -> int:
        return __asset_id.value
    func clear_asset_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __asset_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_asset_id(value : int) -> void:
        __asset_id.value = value

    var __count: PBField
    func has_count() -> bool:
        if __count.value != null:
            return true
        return false
    func get_count() -> int:
        return __count.value
    func clear_count() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_count(value : int) -> void:
        __count.value = value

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

class ItemCostResult:
    extends RefCounted
    func _init():
        var service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __consumed_count = PBField.new("consumed_count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __consumed_count
        data[__consumed_count.tag] = service

        __remaining_count = PBField.new("remaining_count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __remaining_count
        data[__remaining_count.tag] = service

    var data = {}

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __consumed_count: PBField
    func has_consumed_count() -> bool:
        if __consumed_count.value != null:
            return true
        return false
    func get_consumed_count() -> int:
        return __consumed_count.value
    func clear_consumed_count() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __consumed_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_consumed_count(value : int) -> void:
        __consumed_count.value = value

    var __remaining_count: PBField
    func has_remaining_count() -> bool:
        if __remaining_count.value != null:
            return true
        return false
    func get_remaining_count() -> int:
        return __remaining_count.value
    func clear_remaining_count() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __remaining_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_remaining_count(value : int) -> void:
        __remaining_count.value = value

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

class ItemContainerRecord:
    extends RefCounted
    func _init():
        var service

        var __item_count_map_default: Array = []
        __item_count_map = PBField.new("item_count_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 1, true, __item_count_map_default)
        service = PBServiceField.new()
        service.field = __item_count_map
        service.func_ref = Callable(self, "add_empty_item_count_map")
        data[__item_count_map.tag] = service

        var __equipment_record_map_default: Array = []
        __equipment_record_map = PBField.new("equipment_record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 2, true, __equipment_record_map_default)
        service = PBServiceField.new()
        service.field = __equipment_record_map
        service.func_ref = Callable(self, "add_empty_equipment_record_map")
        data[__equipment_record_map.tag] = service

    var data = {}

    var __item_count_map: PBField
    func get_raw_item_count_map():
        return __item_count_map.value
    func get_item_count_map():
        return PBPacker.construct_map(__item_count_map.value)
    func clear_item_count_map():
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_count_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_item_count_map() -> ItemContainerRecord.map_type_item_count_map:
        var element = ItemContainerRecord.map_type_item_count_map.new()
        __item_count_map.value.append(element)
        return element
    func add_item_count_map(a_key, a_value) -> void:
        var idx = -1
        for i in range(__item_count_map.value.size()):
            if __item_count_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = ItemContainerRecord.map_type_item_count_map.new()
        element.set_key(a_key)
        element.set_value(a_value)
        if idx != -1:
            __item_count_map.value[idx] = element
        else:
            __item_count_map.value.append(element)

    var __equipment_record_map: PBField
    func get_raw_equipment_record_map():
        return __equipment_record_map.value
    func get_equipment_record_map():
        return PBPacker.construct_map(__equipment_record_map.value)
    func clear_equipment_record_map():
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __equipment_record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_equipment_record_map() -> ItemContainerRecord.map_type_equipment_record_map:
        var element = ItemContainerRecord.map_type_equipment_record_map.new()
        __equipment_record_map.value.append(element)
        return element
    func add_equipment_record_map(a_key) -> EquipmentRecord:
        var idx = -1
        for i in range(__equipment_record_map.value.size()):
            if __equipment_record_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = ItemContainerRecord.map_type_equipment_record_map.new()
        element.set_key(a_key)
        if idx != -1:
            __equipment_record_map.value[idx] = element
        else:
            __equipment_record_map.value.append(element)
        return element.new_value()

    class map_type_item_count_map:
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

    class map_type_equipment_record_map:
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
        func get_value() -> EquipmentRecord:
            return __value.value
        func clear_value() -> void:
            data[2].state = PB_SERVICE_STATE.UNFILLED
            __value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        func new_value() -> EquipmentRecord:
            __value.value = EquipmentRecord.new()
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

class ItemStackTransfer:
    extends RefCounted
    func _init():
        var service

        __asset_id = PBField.new("asset_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __asset_id
        data[__asset_id.tag] = service

        __count = PBField.new("count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __count
        data[__count.tag] = service

    var data = {}

    var __asset_id: PBField
    func has_asset_id() -> bool:
        if __asset_id.value != null:
            return true
        return false
    func get_asset_id() -> int:
        return __asset_id.value
    func clear_asset_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __asset_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_asset_id(value : int) -> void:
        __asset_id.value = value

    var __count: PBField
    func has_count() -> bool:
        if __count.value != null:
            return true
        return false
    func get_count() -> int:
        return __count.value
    func clear_count() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_count(value : int) -> void:
        __count.value = value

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

class ItemUseReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __target_pet_uuid = PBField.new("target_pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __target_pet_uuid
        data[__target_pet_uuid.tag] = service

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

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __target_pet_uuid: PBField
    func has_target_pet_uuid() -> bool:
        if __target_pet_uuid.value != null:
            return true
        return false
    func get_target_pet_uuid() -> int:
        return __target_pet_uuid.value
    func clear_target_pet_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __target_pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_target_pet_uuid(value : int) -> void:
        __target_pet_uuid.value = value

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

class ItemUseRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __target_pet_uuid = PBField.new("target_pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __target_pet_uuid
        data[__target_pet_uuid.tag] = service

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

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __target_pet_uuid: PBField
    func has_target_pet_uuid() -> bool:
        if __target_pet_uuid.value != null:
            return true
        return false
    func get_target_pet_uuid() -> int:
        return __target_pet_uuid.value
    func clear_target_pet_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __target_pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_target_pet_uuid(value : int) -> void:
        __target_pet_uuid.value = value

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

class ItemWarehouseDepositReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __stack = PBField.new("stack", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __stack
        service.func_ref = Callable(self, "new_stack")
        data[__stack.tag] = service

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

    var data = {}

    enum ItemCase {
        ITEM_NOT_SET = 0,
        STACK = 10,
        EQUIPMENT_UUID = 11,
    }
    var _item_case: int = 0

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

    var __stack: PBField
    func has_stack() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_stack() -> ItemStackTransfer:
        return __stack.value
    func clear_stack() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_stack() -> ItemStackTransfer:
        data[10].state = PB_SERVICE_STATE.FILLED
        _item_case = 10
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = ItemStackTransfer.new()
        return __stack.value

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        _item_case = 0
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _item_case = 11
        __equipment_uuid.value = value

    func get_item_case() -> int:
        return _item_case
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

class ItemWarehouseDepositRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __stack = PBField.new("stack", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __stack
        service.func_ref = Callable(self, "new_stack")
        data[__stack.tag] = service

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

    var data = {}

    enum ItemCase {
        ITEM_NOT_SET = 0,
        STACK = 10,
        EQUIPMENT_UUID = 11,
    }
    var _item_case: int = 0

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

    var __stack: PBField
    func has_stack() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_stack() -> ItemStackTransfer:
        return __stack.value
    func clear_stack() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_stack() -> ItemStackTransfer:
        data[10].state = PB_SERVICE_STATE.FILLED
        _item_case = 10
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = ItemStackTransfer.new()
        return __stack.value

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        _item_case = 0
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _item_case = 11
        __equipment_uuid.value = value

    func get_item_case() -> int:
        return _item_case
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

class ItemWarehouseWithdrawReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __stack = PBField.new("stack", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __stack
        service.func_ref = Callable(self, "new_stack")
        data[__stack.tag] = service

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

    var data = {}

    enum ItemCase {
        ITEM_NOT_SET = 0,
        STACK = 10,
        EQUIPMENT_UUID = 11,
    }
    var _item_case: int = 0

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

    var __stack: PBField
    func has_stack() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_stack() -> ItemStackTransfer:
        return __stack.value
    func clear_stack() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_stack() -> ItemStackTransfer:
        data[10].state = PB_SERVICE_STATE.FILLED
        _item_case = 10
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = ItemStackTransfer.new()
        return __stack.value

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        _item_case = 0
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _item_case = 11
        __equipment_uuid.value = value

    func get_item_case() -> int:
        return _item_case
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

class ItemWarehouseWithdrawRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __stack = PBField.new("stack", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __stack
        service.func_ref = Callable(self, "new_stack")
        data[__stack.tag] = service

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

    var data = {}

    enum ItemCase {
        ITEM_NOT_SET = 0,
        STACK = 10,
        EQUIPMENT_UUID = 11,
    }
    var _item_case: int = 0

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

    var __stack: PBField
    func has_stack() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_stack() -> ItemStackTransfer:
        return __stack.value
    func clear_stack() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_stack() -> ItemStackTransfer:
        data[10].state = PB_SERVICE_STATE.FILLED
        _item_case = 10
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __stack.value = ItemStackTransfer.new()
        return __stack.value

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        _item_case = 0
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __stack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _item_case = 11
        __equipment_uuid.value = value

    func get_item_case() -> int:
        return _item_case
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

class ShopPurchaseReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __quantity = PBField.new("quantity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __quantity
        data[__quantity.tag] = service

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

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __quantity: PBField
    func has_quantity() -> bool:
        if __quantity.value != null:
            return true
        return false
    func get_quantity() -> int:
        return __quantity.value
    func clear_quantity() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __quantity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_quantity(value : int) -> void:
        __quantity.value = value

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

class ShopPurchaseRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __item_count = PBField.new("item_count", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_count
        data[__item_count.tag] = service

        __quantity = PBField.new("quantity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __quantity
        data[__quantity.tag] = service

        __used_uuid = PBField.new("used_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __used_uuid
        data[__used_uuid.tag] = service

        var __cost_result_list_default: Array[ItemCostResult] = []
        __cost_result_list = PBField.new("cost_result_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 6, true, __cost_result_list_default)
        service = PBServiceField.new()
        service.field = __cost_result_list
        service.func_ref = Callable(self, "add_cost_result_list")
        data[__cost_result_list.tag] = service

        var __equipment_record_list_default: Array[EquipmentRecord] = []
        __equipment_record_list = PBField.new("equipment_record_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 7, true, __equipment_record_list_default)
        service = PBServiceField.new()
        service.field = __equipment_record_list
        service.func_ref = Callable(self, "add_equipment_record_list")
        data[__equipment_record_list.tag] = service

        __item_remaining_count = PBField.new("item_remaining_count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __item_remaining_count
        data[__item_remaining_count.tag] = service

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

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __item_count: PBField
    func has_item_count() -> bool:
        if __item_count.value != null:
            return true
        return false
    func get_item_count() -> int:
        return __item_count.value
    func clear_item_count() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __item_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_count(value : int) -> void:
        __item_count.value = value

    var __quantity: PBField
    func has_quantity() -> bool:
        if __quantity.value != null:
            return true
        return false
    func get_quantity() -> int:
        return __quantity.value
    func clear_quantity() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __quantity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_quantity(value : int) -> void:
        __quantity.value = value

    var __used_uuid: PBField
    func has_used_uuid() -> bool:
        if __used_uuid.value != null:
            return true
        return false
    func get_used_uuid() -> int:
        return __used_uuid.value
    func clear_used_uuid() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __used_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_used_uuid(value : int) -> void:
        __used_uuid.value = value

    var __cost_result_list: PBField
    func get_cost_result_list() -> Array[ItemCostResult]:
        return __cost_result_list.value
    func clear_cost_result_list() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __cost_result_list.value.clear()
    func add_cost_result_list() -> ItemCostResult:
        var element = ItemCostResult.new()
        __cost_result_list.value.append(element)
        return element

    var __equipment_record_list: PBField
    func get_equipment_record_list() -> Array[EquipmentRecord]:
        return __equipment_record_list.value
    func clear_equipment_record_list() -> void:
        data[7].state = PB_SERVICE_STATE.UNFILLED
        __equipment_record_list.value.clear()
    func add_equipment_record_list() -> EquipmentRecord:
        var element = EquipmentRecord.new()
        __equipment_record_list.value.append(element)
        return element

    var __item_remaining_count: PBField
    func has_item_remaining_count() -> bool:
        if __item_remaining_count.value != null:
            return true
        return false
    func get_item_remaining_count() -> int:
        return __item_remaining_count.value
    func clear_item_remaining_count() -> void:
        data[8].state = PB_SERVICE_STATE.UNFILLED
        __item_remaining_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_item_remaining_count(value : int) -> void:
        __item_remaining_count.value = value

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

class ItemSynthesisReq:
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

        var __material_list_default: Array[ItemElement] = []
        __material_list = PBField.new("material_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 3, true, __material_list_default)
        service = PBServiceField.new()
        service.field = __material_list
        service.func_ref = Callable(self, "add_material_list")
        data[__material_list.tag] = service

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

    var __material_list: PBField
    func get_material_list() -> Array[ItemElement]:
        return __material_list.value
    func clear_material_list() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __material_list.value.clear()
    func add_material_list() -> ItemElement:
        var element = ItemElement.new()
        __material_list.value.append(element)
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

class ItemSynthesisRes:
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

        __matched = PBField.new("matched", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __matched
        data[__matched.tag] = service

        __result_equipment = PBField.new("result_equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __result_equipment
        service.func_ref = Callable(self, "new_result_equipment")
        data[__result_equipment.tag] = service

        __returned_material = PBField.new("returned_material", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __returned_material
        service.func_ref = Callable(self, "new_returned_material")
        data[__returned_material.tag] = service

        var __material_cost_result_list_default: Array[ItemCostResult] = []
        __material_cost_result_list = PBField.new("material_cost_result_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 6, true, __material_cost_result_list_default)
        service = PBServiceField.new()
        service.field = __material_cost_result_list
        service.func_ref = Callable(self, "add_material_cost_result_list")
        data[__material_cost_result_list.tag] = service

        __used_uuid = PBField.new("used_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __used_uuid
        data[__used_uuid.tag] = service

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

    var __matched: PBField
    func has_matched() -> bool:
        if __matched.value != null:
            return true
        return false
    func get_matched() -> bool:
        return __matched.value
    func clear_matched() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __matched.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_matched(value : bool) -> void:
        __matched.value = value

    var __result_equipment: PBField
    func has_result_equipment() -> bool:
        if __result_equipment.value != null:
            return true
        return false
    func get_result_equipment() -> EquipmentRecord:
        return __result_equipment.value
    func clear_result_equipment() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __result_equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_result_equipment() -> EquipmentRecord:
        __result_equipment.value = EquipmentRecord.new()
        return __result_equipment.value

    var __returned_material: PBField
    func has_returned_material() -> bool:
        if __returned_material.value != null:
            return true
        return false
    func get_returned_material() -> ItemElement:
        return __returned_material.value
    func clear_returned_material() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __returned_material.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_returned_material() -> ItemElement:
        __returned_material.value = ItemElement.new()
        return __returned_material.value

    var __material_cost_result_list: PBField
    func get_material_cost_result_list() -> Array[ItemCostResult]:
        return __material_cost_result_list.value
    func clear_material_cost_result_list() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __material_cost_result_list.value.clear()
    func add_material_cost_result_list() -> ItemCostResult:
        var element = ItemCostResult.new()
        __material_cost_result_list.value.append(element)
        return element

    var __used_uuid: PBField
    func has_used_uuid() -> bool:
        if __used_uuid.value != null:
            return true
        return false
    func get_used_uuid() -> int:
        return __used_uuid.value
    func clear_used_uuid() -> void:
        data[7].state = PB_SERVICE_STATE.UNFILLED
        __used_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_used_uuid(value : int) -> void:
        __used_uuid.value = value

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

class EquipmentSkillAttachReq:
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

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

        var __material_list_default: Array[ItemElement] = []
        __material_list = PBField.new("material_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 4, true, __material_list_default)
        service = PBServiceField.new()
        service.field = __material_list
        service.func_ref = Callable(self, "add_material_list")
        data[__material_list.tag] = service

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

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        if __equipment_uuid.value != null:
            return true
        return false
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __equipment_uuid.value = value

    var __material_list: PBField
    func get_material_list() -> Array[ItemElement]:
        return __material_list.value
    func clear_material_list() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __material_list.value.clear()
    func add_material_list() -> ItemElement:
        var element = ItemElement.new()
        __material_list.value.append(element)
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

class EquipmentSkillAttachRes:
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

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

        __matched = PBField.new("matched", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __matched
        data[__matched.tag] = service

        __result_equipment = PBField.new("result_equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __result_equipment
        service.func_ref = Callable(self, "new_result_equipment")
        data[__result_equipment.tag] = service

        var __material_cost_result_list_default: Array[ItemCostResult] = []
        __material_cost_result_list = PBField.new("material_cost_result_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 6, true, __material_cost_result_list_default)
        service = PBServiceField.new()
        service.field = __material_cost_result_list
        service.func_ref = Callable(self, "add_material_cost_result_list")
        data[__material_cost_result_list.tag] = service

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

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        if __equipment_uuid.value != null:
            return true
        return false
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __equipment_uuid.value = value

    var __matched: PBField
    func has_matched() -> bool:
        if __matched.value != null:
            return true
        return false
    func get_matched() -> bool:
        return __matched.value
    func clear_matched() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __matched.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_matched(value : bool) -> void:
        __matched.value = value

    var __result_equipment: PBField
    func has_result_equipment() -> bool:
        if __result_equipment.value != null:
            return true
        return false
    func get_result_equipment() -> EquipmentRecord:
        return __result_equipment.value
    func clear_result_equipment() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __result_equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_result_equipment() -> EquipmentRecord:
        __result_equipment.value = EquipmentRecord.new()
        return __result_equipment.value

    var __material_cost_result_list: PBField
    func get_material_cost_result_list() -> Array[ItemCostResult]:
        return __material_cost_result_list.value
    func clear_material_cost_result_list() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __material_cost_result_list.value.clear()
    func add_material_cost_result_list() -> ItemCostResult:
        var element = ItemCostResult.new()
        __material_cost_result_list.value.append(element)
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

class EquipmentElementAttachReq:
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

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

        var __material_list_default: Array[ItemElement] = []
        __material_list = PBField.new("material_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 4, true, __material_list_default)
        service = PBServiceField.new()
        service.field = __material_list
        service.func_ref = Callable(self, "add_material_list")
        data[__material_list.tag] = service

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

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        if __equipment_uuid.value != null:
            return true
        return false
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __equipment_uuid.value = value

    var __material_list: PBField
    func get_material_list() -> Array[ItemElement]:
        return __material_list.value
    func clear_material_list() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __material_list.value.clear()
    func add_material_list() -> ItemElement:
        var element = ItemElement.new()
        __material_list.value.append(element)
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

class EquipmentElementAttachRes:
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

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

        __matched = PBField.new("matched", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __matched
        data[__matched.tag] = service

        __result_equipment = PBField.new("result_equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __result_equipment
        service.func_ref = Callable(self, "new_result_equipment")
        data[__result_equipment.tag] = service

        var __material_cost_result_list_default: Array[ItemCostResult] = []
        __material_cost_result_list = PBField.new("material_cost_result_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 6, true, __material_cost_result_list_default)
        service = PBServiceField.new()
        service.field = __material_cost_result_list
        service.func_ref = Callable(self, "add_material_cost_result_list")
        data[__material_cost_result_list.tag] = service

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

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        if __equipment_uuid.value != null:
            return true
        return false
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __equipment_uuid.value = value

    var __matched: PBField
    func has_matched() -> bool:
        if __matched.value != null:
            return true
        return false
    func get_matched() -> bool:
        return __matched.value
    func clear_matched() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __matched.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_matched(value : bool) -> void:
        __matched.value = value

    var __result_equipment: PBField
    func has_result_equipment() -> bool:
        if __result_equipment.value != null:
            return true
        return false
    func get_result_equipment() -> EquipmentRecord:
        return __result_equipment.value
    func clear_result_equipment() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __result_equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_result_equipment() -> EquipmentRecord:
        __result_equipment.value = EquipmentRecord.new()
        return __result_equipment.value

    var __material_cost_result_list: PBField
    func get_material_cost_result_list() -> Array[ItemCostResult]:
        return __material_cost_result_list.value
    func clear_material_cost_result_list() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __material_cost_result_list.value.clear()
    func add_material_cost_result_list() -> ItemCostResult:
        var element = ItemCostResult.new()
        __material_cost_result_list.value.append(element)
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

class CharacterItemChanged:
    extends RefCounted
    func _init():
        var service

        var __item_count_map_default: Array = []
        __item_count_map = PBField.new("item_count_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 1, true, __item_count_map_default)
        service = PBServiceField.new()
        service.field = __item_count_map
        service.func_ref = Callable(self, "add_empty_item_count_map")
        data[__item_count_map.tag] = service

    var data = {}

    var __item_count_map: PBField
    func get_raw_item_count_map():
        return __item_count_map.value
    func get_item_count_map():
        return PBPacker.construct_map(__item_count_map.value)
    func clear_item_count_map():
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_count_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_item_count_map() -> CharacterItemChanged.map_type_item_count_map:
        var element = CharacterItemChanged.map_type_item_count_map.new()
        __item_count_map.value.append(element)
        return element
    func add_item_count_map(a_key, a_value) -> void:
        var idx = -1
        for i in range(__item_count_map.value.size()):
            if __item_count_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = CharacterItemChanged.map_type_item_count_map.new()
        element.set_key(a_key)
        element.set_value(a_value)
        if idx != -1:
            __item_count_map.value[idx] = element
        else:
            __item_count_map.value.append(element)

    class map_type_item_count_map:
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

class CharacterContainerChanged:
    extends RefCounted
    func _init():
        var service

        __item_bag = PBField.new("item_bag", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_bag
        service.func_ref = Callable(self, "new_item_bag")
        data[__item_bag.tag] = service

        __used_uuid = PBField.new("used_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __used_uuid
        data[__used_uuid.tag] = service

    var data = {}

    var __item_bag: PBField
    func has_item_bag() -> bool:
        if __item_bag.value != null:
            return true
        return false
    func get_item_bag() -> ItemContainerRecord:
        return __item_bag.value
    func clear_item_bag() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_bag.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_bag() -> ItemContainerRecord:
        __item_bag.value = ItemContainerRecord.new()
        return __item_bag.value

    var __used_uuid: PBField
    func has_used_uuid() -> bool:
        if __used_uuid.value != null:
            return true
        return false
    func get_used_uuid() -> int:
        return __used_uuid.value
    func clear_used_uuid() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __used_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_used_uuid(value : int) -> void:
        __used_uuid.value = value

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

class MailRecord:
    extends RefCounted
    func _init():
        var service

        __uuid = PBField.new("uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __uuid
        data[__uuid.tag] = service

        __title = PBField.new("title", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __title
        data[__title.tag] = service

        __content = PBField.new("content", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __content
        data[__content.tag] = service

        __create_timestamp_ms = PBField.new("create_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
        service = PBServiceField.new()
        service.field = __create_timestamp_ms
        data[__create_timestamp_ms.tag] = service

        __expire_timestamp_ms = PBField.new("expire_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
        service = PBServiceField.new()
        service.field = __expire_timestamp_ms
        data[__expire_timestamp_ms.tag] = service

        __is_read = PBField.new("is_read", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __is_read
        data[__is_read.tag] = service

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

    var __title: PBField
    func has_title() -> bool:
        if __title.value != null:
            return true
        return false
    func get_title() -> String:
        return __title.value
    func clear_title() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __title.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_title(value : String) -> void:
        __title.value = value

    var __content: PBField
    func has_content() -> bool:
        if __content.value != null:
            return true
        return false
    func get_content() -> String:
        return __content.value
    func clear_content() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __content.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_content(value : String) -> void:
        __content.value = value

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

    var __expire_timestamp_ms: PBField
    func has_expire_timestamp_ms() -> bool:
        if __expire_timestamp_ms.value != null:
            return true
        return false
    func get_expire_timestamp_ms() -> int:
        return __expire_timestamp_ms.value
    func clear_expire_timestamp_ms() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __expire_timestamp_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
    func set_expire_timestamp_ms(value : int) -> void:
        __expire_timestamp_ms.value = value

    var __is_read: PBField
    func has_is_read() -> bool:
        if __is_read.value != null:
            return true
        return false
    func get_is_read() -> bool:
        return __is_read.value
    func clear_is_read() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __is_read.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_is_read(value : bool) -> void:
        __is_read.value = value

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

class MailboxRecord:
    extends RefCounted
    func _init():
        var service

        __used_uuid = PBField.new("used_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __used_uuid
        data[__used_uuid.tag] = service

        var __mail_record_map_default: Array = []
        __mail_record_map = PBField.new("mail_record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 2, true, __mail_record_map_default)
        service = PBServiceField.new()
        service.field = __mail_record_map
        service.func_ref = Callable(self, "add_empty_mail_record_map")
        data[__mail_record_map.tag] = service

    var data = {}

    var __used_uuid: PBField
    func has_used_uuid() -> bool:
        if __used_uuid.value != null:
            return true
        return false
    func get_used_uuid() -> int:
        return __used_uuid.value
    func clear_used_uuid() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __used_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_used_uuid(value : int) -> void:
        __used_uuid.value = value

    var __mail_record_map: PBField
    func get_raw_mail_record_map():
        return __mail_record_map.value
    func get_mail_record_map():
        return PBPacker.construct_map(__mail_record_map.value)
    func clear_mail_record_map():
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __mail_record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_mail_record_map() -> MailboxRecord.map_type_mail_record_map:
        var element = MailboxRecord.map_type_mail_record_map.new()
        __mail_record_map.value.append(element)
        return element
    func add_mail_record_map(a_key) -> MailRecord:
        var idx = -1
        for i in range(__mail_record_map.value.size()):
            if __mail_record_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = MailboxRecord.map_type_mail_record_map.new()
        element.set_key(a_key)
        if idx != -1:
            __mail_record_map.value[idx] = element
        else:
            __mail_record_map.value.append(element)
        return element.new_value()

    class map_type_mail_record_map:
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
        func get_value() -> MailRecord:
            return __value.value
        func clear_value() -> void:
            data[2].state = PB_SERVICE_STATE.UNFILLED
            __value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        func new_value() -> MailRecord:
            __value.value = MailRecord.new()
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

class CharacterMailboxGetReq:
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

class CharacterMailboxGetRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __mailbox_record = PBField.new("mailbox_record", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __mailbox_record
        service.func_ref = Callable(self, "new_mailbox_record")
        data[__mailbox_record.tag] = service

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

    var __mailbox_record: PBField
    func has_mailbox_record() -> bool:
        if __mailbox_record.value != null:
            return true
        return false
    func get_mailbox_record() -> MailboxRecord:
        return __mailbox_record.value
    func clear_mailbox_record() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __mailbox_record.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_mailbox_record() -> MailboxRecord:
        __mailbox_record.value = MailboxRecord.new()
        return __mailbox_record.value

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

class CharacterMailReadReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __mail_uuid = PBField.new("mail_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __mail_uuid
        data[__mail_uuid.tag] = service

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

    var __mail_uuid: PBField
    func has_mail_uuid() -> bool:
        if __mail_uuid.value != null:
            return true
        return false
    func get_mail_uuid() -> int:
        return __mail_uuid.value
    func clear_mail_uuid() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __mail_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_mail_uuid(value : int) -> void:
        __mail_uuid.value = value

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

class CharacterMailReadRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __mail_uuid = PBField.new("mail_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __mail_uuid
        data[__mail_uuid.tag] = service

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

    var __mail_uuid: PBField
    func has_mail_uuid() -> bool:
        if __mail_uuid.value != null:
            return true
        return false
    func get_mail_uuid() -> int:
        return __mail_uuid.value
    func clear_mail_uuid() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __mail_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_mail_uuid(value : int) -> void:
        __mail_uuid.value = value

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

class CharacterMailDeleteReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __mail_uuid = PBField.new("mail_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __mail_uuid
        data[__mail_uuid.tag] = service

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

    var __mail_uuid: PBField
    func has_mail_uuid() -> bool:
        if __mail_uuid.value != null:
            return true
        return false
    func get_mail_uuid() -> int:
        return __mail_uuid.value
    func clear_mail_uuid() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __mail_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_mail_uuid(value : int) -> void:
        __mail_uuid.value = value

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

class CharacterMailDeleteRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __mail_uuid = PBField.new("mail_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __mail_uuid
        data[__mail_uuid.tag] = service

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

    var __mail_uuid: PBField
    func has_mail_uuid() -> bool:
        if __mail_uuid.value != null:
            return true
        return false
    func get_mail_uuid() -> int:
        return __mail_uuid.value
    func clear_mail_uuid() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __mail_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_mail_uuid(value : int) -> void:
        __mail_uuid.value = value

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

class CharacterSystemMailChanged:
    extends RefCounted
    func _init():
        var service

        __mail_record = PBField.new("mail_record", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __mail_record
        service.func_ref = Callable(self, "new_mail_record")
        data[__mail_record.tag] = service

    var data = {}

    var __mail_record: PBField
    func has_mail_record() -> bool:
        if __mail_record.value != null:
            return true
        return false
    func get_mail_record() -> MailRecord:
        return __mail_record.value
    func clear_mail_record() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __mail_record.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_mail_record() -> MailRecord:
        __mail_record.value = MailRecord.new()
        return __mail_record.value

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

class MapPathPoint:
    extends RefCounted
    func _init():
        var service

        __x = PBField.new("x", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __x
        data[__x.tag] = service

        __y = PBField.new("y", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __y
        data[__y.tag] = service

        __direction = PBField.new("direction", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __direction
        data[__direction.tag] = service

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
        __x.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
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
        __y.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_y(value : int) -> void:
        __y.value = value

    var __direction: PBField
    func has_direction() -> bool:
        if __direction.value != null:
            return true
        return false
    func get_direction():
        return __direction.value
    func clear_direction() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __direction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_direction(value) -> void:
        __direction.value = value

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

class MapMovementState:
    extends RefCounted
    func _init():
        var service

        __position = PBField.new("position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __position
        service.func_ref = Callable(self, "new_position")
        data[__position.tag] = service

        var __remaining_path_default: Array[MapPathPoint] = []
        __remaining_path = PBField.new("remaining_path", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __remaining_path_default)
        service = PBServiceField.new()
        service.field = __remaining_path
        service.func_ref = Callable(self, "add_remaining_path")
        data[__remaining_path.tag] = service

        __next_step_remaining_ms = PBField.new("next_step_remaining_ms", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __next_step_remaining_ms
        data[__next_step_remaining_ms.tag] = service

        var __step_due_ms_default: Array[int] = []
        __step_due_ms = PBField.new("step_due_ms", PB_DATA_TYPE.UINT32, PB_RULE.REPEATED, 4, true, __step_due_ms_default)
        service = PBServiceField.new()
        service.field = __step_due_ms
        data[__step_due_ms.tag] = service

    var data = {}

    var __position: PBField
    func has_position() -> bool:
        if __position.value != null:
            return true
        return false
    func get_position() -> MapPathPoint:
        return __position.value
    func clear_position() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_position() -> MapPathPoint:
        __position.value = MapPathPoint.new()
        return __position.value

    var __remaining_path: PBField
    func get_remaining_path() -> Array[MapPathPoint]:
        return __remaining_path.value
    func clear_remaining_path() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __remaining_path.value.clear()
    func add_remaining_path() -> MapPathPoint:
        var element = MapPathPoint.new()
        __remaining_path.value.append(element)
        return element

    var __next_step_remaining_ms: PBField
    func has_next_step_remaining_ms() -> bool:
        if __next_step_remaining_ms.value != null:
            return true
        return false
    func get_next_step_remaining_ms() -> int:
        return __next_step_remaining_ms.value
    func clear_next_step_remaining_ms() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __next_step_remaining_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_next_step_remaining_ms(value : int) -> void:
        __next_step_remaining_ms.value = value

    var __step_due_ms: PBField
    func get_step_due_ms() -> Array[int]:
        return __step_due_ms.value
    func clear_step_due_ms() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __step_due_ms.value.clear()
    func add_step_due_ms(value : int) -> void:
        __step_due_ms.value.append(value)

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

class MapCharacterInfo:
    extends RefCounted
    func _init():
        var service

        __character = PBField.new("character", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __character
        service.func_ref = Callable(self, "new_character")
        data[__character.tag] = service

        __character_id = PBField.new("character_id", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_id
        data[__character_id.tag] = service

        __nick = PBField.new("nick", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __nick
        data[__nick.tag] = service

        __rebirth_count = PBField.new("rebirth_count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __rebirth_count
        data[__rebirth_count.tag] = service

        __exp = PBField.new("exp", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __exp
        data[__exp.tag] = service

        __mount_pet_id = PBField.new("mount_pet_id", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __mount_pet_id
        data[__mount_pet_id.tag] = service

        __team_enabled = PBField.new("team_enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __team_enabled
        data[__team_enabled.tag] = service

        __in_combat = PBField.new("in_combat", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __in_combat
        data[__in_combat.tag] = service

        __movement = PBField.new("movement", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 9, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __movement
        service.func_ref = Callable(self, "new_movement")
        data[__movement.tag] = service

    var data = {}

    var __character: PBField
    func has_character() -> bool:
        if __character.value != null:
            return true
        return false
    func get_character() -> CharacterKey:
        return __character.value
    func clear_character() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __character.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_character() -> CharacterKey:
        __character.value = CharacterKey.new()
        return __character.value

    var __character_id: PBField
    func has_character_id() -> bool:
        if __character_id.value != null:
            return true
        return false
    func get_character_id() -> int:
        return __character_id.value
    func clear_character_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __character_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_character_id(value : int) -> void:
        __character_id.value = value

    var __nick: PBField
    func has_nick() -> bool:
        if __nick.value != null:
            return true
        return false
    func get_nick() -> String:
        return __nick.value
    func clear_nick() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __nick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_nick(value : String) -> void:
        __nick.value = value

    var __rebirth_count: PBField
    func has_rebirth_count() -> bool:
        if __rebirth_count.value != null:
            return true
        return false
    func get_rebirth_count() -> int:
        return __rebirth_count.value
    func clear_rebirth_count() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __rebirth_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_rebirth_count(value : int) -> void:
        __rebirth_count.value = value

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

    var __mount_pet_id: PBField
    func has_mount_pet_id() -> bool:
        if __mount_pet_id.value != null:
            return true
        return false
    func get_mount_pet_id() -> int:
        return __mount_pet_id.value
    func clear_mount_pet_id() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __mount_pet_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_mount_pet_id(value : int) -> void:
        __mount_pet_id.value = value

    var __team_enabled: PBField
    func has_team_enabled() -> bool:
        if __team_enabled.value != null:
            return true
        return false
    func get_team_enabled() -> bool:
        return __team_enabled.value
    func clear_team_enabled() -> void:
        data[7].state = PB_SERVICE_STATE.UNFILLED
        __team_enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_team_enabled(value : bool) -> void:
        __team_enabled.value = value

    var __in_combat: PBField
    func has_in_combat() -> bool:
        if __in_combat.value != null:
            return true
        return false
    func get_in_combat() -> bool:
        return __in_combat.value
    func clear_in_combat() -> void:
        data[8].state = PB_SERVICE_STATE.UNFILLED
        __in_combat.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_in_combat(value : bool) -> void:
        __in_combat.value = value

    var __movement: PBField
    func has_movement() -> bool:
        if __movement.value != null:
            return true
        return false
    func get_movement() -> MapMovementState:
        return __movement.value
    func clear_movement() -> void:
        data[9].state = PB_SERVICE_STATE.UNFILLED
        __movement.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_movement() -> MapMovementState:
        __movement.value = MapMovementState.new()
        return __movement.value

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

class CharacterMapTeam:
    extends RefCounted
    func _init():
        var service

        var __character_list_default: Array[MapCharacterInfo] = []
        __character_list = PBField.new("character_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 1, true, __character_list_default)
        service = PBServiceField.new()
        service.field = __character_list
        service.func_ref = Callable(self, "add_character_list")
        data[__character_list.tag] = service

    var data = {}

    var __character_list: PBField
    func get_character_list() -> Array[MapCharacterInfo]:
        return __character_list.value
    func clear_character_list() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __character_list.value.clear()
    func add_character_list() -> MapCharacterInfo:
        var element = MapCharacterInfo.new()
        __character_list.value.append(element)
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

class CharacterMapEnterReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __map_id = PBField.new("map_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __map_id
        data[__map_id.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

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

    var __map_id: PBField
    func has_map_id() -> bool:
        if __map_id.value != null:
            return true
        return false
    func get_map_id() -> int:
        return __map_id.value
    func clear_map_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __map_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_map_id(value : int) -> void:
        __map_id.value = value

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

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

class CharacterMapEnterRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __map_id = PBField.new("map_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __map_id
        data[__map_id.tag] = service

        var __team_list_default: Array[CharacterMapTeam] = []
        __team_list = PBField.new("team_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 3, true, __team_list_default)
        service = PBServiceField.new()
        service.field = __team_list
        service.func_ref = Callable(self, "add_team_list")
        data[__team_list.tag] = service

        __self_movement = PBField.new("self_movement", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __self_movement
        service.func_ref = Callable(self, "new_self_movement")
        data[__self_movement.tag] = service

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

    var __map_id: PBField
    func has_map_id() -> bool:
        if __map_id.value != null:
            return true
        return false
    func get_map_id() -> int:
        return __map_id.value
    func clear_map_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __map_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_map_id(value : int) -> void:
        __map_id.value = value

    var __team_list: PBField
    func get_team_list() -> Array[CharacterMapTeam]:
        return __team_list.value
    func clear_team_list() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __team_list.value.clear()
    func add_team_list() -> CharacterMapTeam:
        var element = CharacterMapTeam.new()
        __team_list.value.append(element)
        return element

    var __self_movement: PBField
    func has_self_movement() -> bool:
        if __self_movement.value != null:
            return true
        return false
    func get_self_movement() -> MapMovementState:
        return __self_movement.value
    func clear_self_movement() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __self_movement.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_self_movement() -> MapMovementState:
        __self_movement.value = MapMovementState.new()
        return __self_movement.value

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

class MovePathReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        var __path_default: Array[MapPathPoint] = []
        __path = PBField.new("path", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __path_default)
        service = PBServiceField.new()
        service.field = __path
        service.func_ref = Callable(self, "add_path")
        data[__path.tag] = service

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

    var __path: PBField
    func get_path() -> Array[MapPathPoint]:
        return __path.value
    func clear_path() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __path.value.clear()
    func add_path() -> MapPathPoint:
        var element = MapPathPoint.new()
        __path.value.append(element)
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

class MovePathRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __movement = PBField.new("movement", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __movement
        service.func_ref = Callable(self, "new_movement")
        data[__movement.tag] = service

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

    var __movement: PBField
    func has_movement() -> bool:
        if __movement.value != null:
            return true
        return false
    func get_movement() -> MapMovementState:
        return __movement.value
    func clear_movement() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __movement.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_movement() -> MapMovementState:
        __movement.value = MapMovementState.new()
        return __movement.value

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

class EntityMoveNotify:
    extends RefCounted
    func _init():
        var service

        __target_character_uuid = PBField.new("target_character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __target_character_uuid
        data[__target_character_uuid.tag] = service

        __entity = PBField.new("entity", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __entity
        service.func_ref = Callable(self, "new_entity")
        data[__entity.tag] = service

        var __path_default: Array[MapPathPoint] = []
        __path = PBField.new("path", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 3, true, __path_default)
        service = PBServiceField.new()
        service.field = __path
        service.func_ref = Callable(self, "add_path")
        data[__path.tag] = service

        __first_step_remaining_ms = PBField.new("first_step_remaining_ms", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __first_step_remaining_ms
        data[__first_step_remaining_ms.tag] = service

        var __step_due_ms_default: Array[int] = []
        __step_due_ms = PBField.new("step_due_ms", PB_DATA_TYPE.UINT32, PB_RULE.REPEATED, 5, true, __step_due_ms_default)
        service = PBServiceField.new()
        service.field = __step_due_ms
        data[__step_due_ms.tag] = service

    var data = {}

    var __target_character_uuid: PBField
    func has_target_character_uuid() -> bool:
        if __target_character_uuid.value != null:
            return true
        return false
    func get_target_character_uuid() -> int:
        return __target_character_uuid.value
    func clear_target_character_uuid() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __target_character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_target_character_uuid(value : int) -> void:
        __target_character_uuid.value = value

    var __entity: PBField
    func has_entity() -> bool:
        if __entity.value != null:
            return true
        return false
    func get_entity() -> CharacterKey:
        return __entity.value
    func clear_entity() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __entity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_entity() -> CharacterKey:
        __entity.value = CharacterKey.new()
        return __entity.value

    var __path: PBField
    func get_path() -> Array[MapPathPoint]:
        return __path.value
    func clear_path() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __path.value.clear()
    func add_path() -> MapPathPoint:
        var element = MapPathPoint.new()
        __path.value.append(element)
        return element

    var __first_step_remaining_ms: PBField
    func has_first_step_remaining_ms() -> bool:
        if __first_step_remaining_ms.value != null:
            return true
        return false
    func get_first_step_remaining_ms() -> int:
        return __first_step_remaining_ms.value
    func clear_first_step_remaining_ms() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __first_step_remaining_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_first_step_remaining_ms(value : int) -> void:
        __first_step_remaining_ms.value = value

    var __step_due_ms: PBField
    func get_step_due_ms() -> Array[int]:
        return __step_due_ms.value
    func clear_step_due_ms() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __step_due_ms.value.clear()
    func add_step_due_ms(value : int) -> void:
        __step_due_ms.value.append(value)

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

class MoveSyncNotify:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __position = PBField.new("position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __position
        service.func_ref = Callable(self, "new_position")
        data[__position.tag] = service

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

    var __position: PBField
    func has_position() -> bool:
        if __position.value != null:
            return true
        return false
    func get_position() -> MapPathPoint:
        return __position.value
    func clear_position() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_position() -> MapPathPoint:
        __position.value = MapPathPoint.new()
        return __position.value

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

enum EntityStopReason {
    EntityStopReason_Completed = 0,
    EntityStopReason_Replaced = 1,
    EntityStopReason_Interrupted = 2,
    EntityStopReason_Blocked = 3,
    EntityStopReason_Teleport = 4
}

class EntityStopNotify:
    extends RefCounted
    func _init():
        var service

        __target_character_uuid = PBField.new("target_character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __target_character_uuid
        data[__target_character_uuid.tag] = service

        __entity = PBField.new("entity", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __entity
        service.func_ref = Callable(self, "new_entity")
        data[__entity.tag] = service

        __position = PBField.new("position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __position
        service.func_ref = Callable(self, "new_position")
        data[__position.tag] = service

        __reason = PBField.new("reason", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __reason
        data[__reason.tag] = service

    var data = {}

    var __target_character_uuid: PBField
    func has_target_character_uuid() -> bool:
        if __target_character_uuid.value != null:
            return true
        return false
    func get_target_character_uuid() -> int:
        return __target_character_uuid.value
    func clear_target_character_uuid() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __target_character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_target_character_uuid(value : int) -> void:
        __target_character_uuid.value = value

    var __entity: PBField
    func has_entity() -> bool:
        if __entity.value != null:
            return true
        return false
    func get_entity() -> CharacterKey:
        return __entity.value
    func clear_entity() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __entity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_entity() -> CharacterKey:
        __entity.value = CharacterKey.new()
        return __entity.value

    var __position: PBField
    func has_position() -> bool:
        if __position.value != null:
            return true
        return false
    func get_position() -> MapPathPoint:
        return __position.value
    func clear_position() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_position() -> MapPathPoint:
        __position.value = MapPathPoint.new()
        return __position.value

    var __reason: PBField
    func has_reason() -> bool:
        if __reason.value != null:
            return true
        return false
    func get_reason():
        return __reason.value
    func clear_reason() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __reason.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_reason(value) -> void:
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

class TeleportNotify:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __map_id = PBField.new("map_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __map_id
        data[__map_id.tag] = service

        __position = PBField.new("position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __position
        service.func_ref = Callable(self, "new_position")
        data[__position.tag] = service

        var __team_list_default: Array[CharacterMapTeam] = []
        __team_list = PBField.new("team_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 4, true, __team_list_default)
        service = PBServiceField.new()
        service.field = __team_list
        service.func_ref = Callable(self, "add_team_list")
        data[__team_list.tag] = service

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

    var __map_id: PBField
    func has_map_id() -> bool:
        if __map_id.value != null:
            return true
        return false
    func get_map_id() -> int:
        return __map_id.value
    func clear_map_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __map_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_map_id(value : int) -> void:
        __map_id.value = value

    var __position: PBField
    func has_position() -> bool:
        if __position.value != null:
            return true
        return false
    func get_position() -> MapPathPoint:
        return __position.value
    func clear_position() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __position.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_position() -> MapPathPoint:
        __position.value = MapPathPoint.new()
        return __position.value

    var __team_list: PBField
    func get_team_list() -> Array[CharacterMapTeam]:
        return __team_list.value
    func clear_team_list() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __team_list.value.clear()
    func add_team_list() -> CharacterMapTeam:
        var element = CharacterMapTeam.new()
        __team_list.value.append(element)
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

class CharacterMapEventNotify:
    extends RefCounted
    func _init():
        var service

        __target_character_uuid = PBField.new("target_character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __target_character_uuid
        data[__target_character_uuid.tag] = service

        __map_join = PBField.new("map_join", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __map_join
        service.func_ref = Callable(self, "new_map_join")
        data[__map_join.tag] = service

        __map_leave = PBField.new("map_leave", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __map_leave
        service.func_ref = Callable(self, "new_map_leave")
        data[__map_leave.tag] = service

        __team_leave = PBField.new("team_leave", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __team_leave
        service.func_ref = Callable(self, "new_team_leave")
        data[__team_leave.tag] = service

        __team_disband = PBField.new("team_disband", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __team_disband
        service.func_ref = Callable(self, "new_team_disband")
        data[__team_disband.tag] = service

        __team_join = PBField.new("team_join", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 15, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __team_join
        service.func_ref = Callable(self, "new_team_join")
        data[__team_join.tag] = service

        __character_update = PBField.new("character_update", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 14, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __character_update
        service.func_ref = Callable(self, "new_character_update")
        data[__character_update.tag] = service

    var data = {}

    enum EventCase {
        EVENT_NOT_SET = 0,
        MAP_JOIN = 10,
        MAP_LEAVE = 11,
        TEAM_LEAVE = 12,
        TEAM_DISBAND = 13,
        TEAM_JOIN = 15,
        CHARACTER_UPDATE = 14,
    }
    var _event_case: int = 0

    var __target_character_uuid: PBField
    func has_target_character_uuid() -> bool:
        if __target_character_uuid.value != null:
            return true
        return false
    func get_target_character_uuid() -> int:
        return __target_character_uuid.value
    func clear_target_character_uuid() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __target_character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_target_character_uuid(value : int) -> void:
        __target_character_uuid.value = value

    var __map_join: PBField
    func has_map_join() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_map_join() -> CharacterMapTeam:
        return __map_join.value
    func clear_map_join() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __map_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_map_join() -> CharacterMapTeam:
        data[10].state = PB_SERVICE_STATE.FILLED
        _event_case = 10
        __map_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __team_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __team_disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __team_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __character_update.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __map_join.value = CharacterMapTeam.new()
        return __map_join.value

    var __map_leave: PBField
    func has_map_leave() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_map_leave() -> CharacterKey:
        return __map_leave.value
    func clear_map_leave() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __map_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_map_leave() -> CharacterKey:
        __map_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _event_case = 11
        __team_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __team_disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __team_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __character_update.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __map_leave.value = CharacterKey.new()
        return __map_leave.value

    var __team_leave: PBField
    func has_team_leave() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_team_leave() -> CharacterKey:
        return __team_leave.value
    func clear_team_leave() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __team_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_team_leave() -> CharacterKey:
        __map_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __map_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _event_case = 12
        __team_disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __team_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __character_update.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __team_leave.value = CharacterKey.new()
        return __team_leave.value

    var __team_disband: PBField
    func has_team_disband() -> bool:
        return data[13].state == PB_SERVICE_STATE.FILLED
    func get_team_disband() -> CharacterKey:
        return __team_disband.value
    func clear_team_disband() -> void:
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __team_disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_team_disband() -> CharacterKey:
        __map_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __map_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __team_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        data[13].state = PB_SERVICE_STATE.FILLED
        _event_case = 13
        __team_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __character_update.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __team_disband.value = CharacterKey.new()
        return __team_disband.value

    var __team_join: PBField
    func has_team_join() -> bool:
        return data[15].state == PB_SERVICE_STATE.FILLED
    func get_team_join() -> CharacterMapTeam:
        return __team_join.value
    func clear_team_join() -> void:
        data[15].state = PB_SERVICE_STATE.UNFILLED
        __team_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_team_join() -> CharacterMapTeam:
        __map_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __map_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __team_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __team_disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        data[15].state = PB_SERVICE_STATE.FILLED
        _event_case = 15
        __character_update.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __team_join.value = CharacterMapTeam.new()
        return __team_join.value

    var __character_update: PBField
    func has_character_update() -> bool:
        return data[14].state == PB_SERVICE_STATE.FILLED
    func get_character_update() -> MapCharacterInfo:
        return __character_update.value
    func clear_character_update() -> void:
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __character_update.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_character_update() -> MapCharacterInfo:
        __map_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __map_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __team_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __team_disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __team_join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[15].state = PB_SERVICE_STATE.UNFILLED
        data[14].state = PB_SERVICE_STATE.FILLED
        _event_case = 14
        __character_update.value = MapCharacterInfo.new()
        return __character_update.value

    func get_event_case() -> int:
        return _event_case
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
    PetAction_Unspecified = 0,
    PetAction_Attack = 1,
    PetAction_Faint = 2,
    PetAction_Hurt = 3,
    PetAction_Defense = 4,
    PetAction_Stand = 5,
    PetAction_Walk = 6,
    PetAction_Max = 7
}

enum PetRarity {
    PetRarity_Unspecified = 0,
    PetRarity_Common = 1,
    PetRarity_Rare = 2,
    PetRarity_Epic = 3,
    PetRarity_Legendary = 4,
    PetRarity_Mythic = 5,
    PetRarity_Max = 6
}

enum PetGrade {
    PetGrade_Unspecified = 0,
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

enum PetSkillLimit {
    PetSkillLimit_Unspecified = 0,
    PetSkillLimit_MaxSlotCount = 7
}

enum PetCarryStatus {
    PetCarryStatus_Unspecified = 0,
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

        __asset_id = PBField.new("asset_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __asset_id
        data[__asset_id.tag] = service

        __nick = PBField.new("nick", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __nick
        data[__nick.tag] = service

        __exp = PBField.new("exp", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __exp
        data[__exp.tag] = service

        __loyalty = PBField.new("loyalty", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __loyalty
        data[__loyalty.tag] = service

        __create_timestamp_ms = PBField.new("create_timestamp_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
        service = PBServiceField.new()
        service.field = __create_timestamp_ms
        data[__create_timestamp_ms.tag] = service

        __rebirth_count = PBField.new("rebirth_count", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __rebirth_count
        data[__rebirth_count.tag] = service

        __carry_status = PBField.new("carry_status", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __carry_status
        data[__carry_status.tag] = service

        var __skill_id_list_default: Array[int] = []
        __skill_id_list = PBField.new("skill_id_list", PB_DATA_TYPE.UINT32, PB_RULE.REPEATED, 9, true, __skill_id_list_default)
        service = PBServiceField.new()
        service.field = __skill_id_list
        data[__skill_id_list.tag] = service

        __grade = PBField.new("grade", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 100, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __grade
        data[__grade.tag] = service

        __saved_base_vitality = PBField.new("saved_base_vitality", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 101, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __saved_base_vitality
        data[__saved_base_vitality.tag] = service

        __saved_base_strength = PBField.new("saved_base_strength", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 102, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __saved_base_strength
        data[__saved_base_strength.tag] = service

        __saved_base_toughness = PBField.new("saved_base_toughness", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 103, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __saved_base_toughness
        data[__saved_base_toughness.tag] = service

        __saved_base_dexterity = PBField.new("saved_base_dexterity", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 104, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __saved_base_dexterity
        data[__saved_base_dexterity.tag] = service

        __raw_vitality = PBField.new("raw_vitality", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 105, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __raw_vitality
        data[__raw_vitality.tag] = service

        __raw_strength = PBField.new("raw_strength", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 106, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __raw_strength
        data[__raw_strength.tag] = service

        __raw_toughness = PBField.new("raw_toughness", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 107, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __raw_toughness
        data[__raw_toughness.tag] = service

        __raw_dexterity = PBField.new("raw_dexterity", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 108, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __raw_dexterity
        data[__raw_dexterity.tag] = service

        __growth_baseline_hp = PBField.new("growth_baseline_hp", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 109, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __growth_baseline_hp
        data[__growth_baseline_hp.tag] = service

        __growth_baseline_attack = PBField.new("growth_baseline_attack", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 110, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __growth_baseline_attack
        data[__growth_baseline_attack.tag] = service

        __growth_baseline_defense = PBField.new("growth_baseline_defense", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 111, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __growth_baseline_defense
        data[__growth_baseline_defense.tag] = service

        __growth_baseline_agility = PBField.new("growth_baseline_agility", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 112, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __growth_baseline_agility
        data[__growth_baseline_agility.tag] = service

        __growth_baseline_level = PBField.new("growth_baseline_level", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 113, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __growth_baseline_level
        data[__growth_baseline_level.tag] = service

        __growth_attribute_id = PBField.new("growth_attribute_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 114, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __growth_attribute_id
        data[__growth_attribute_id.tag] = service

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

    var __asset_id: PBField
    func has_asset_id() -> bool:
        if __asset_id.value != null:
            return true
        return false
    func get_asset_id() -> int:
        return __asset_id.value
    func clear_asset_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __asset_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_asset_id(value : int) -> void:
        __asset_id.value = value

    var __nick: PBField
    func has_nick() -> bool:
        if __nick.value != null:
            return true
        return false
    func get_nick() -> String:
        return __nick.value
    func clear_nick() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __nick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_nick(value : String) -> void:
        __nick.value = value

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

    var __loyalty: PBField
    func has_loyalty() -> bool:
        if __loyalty.value != null:
            return true
        return false
    func get_loyalty() -> int:
        return __loyalty.value
    func clear_loyalty() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __loyalty.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_loyalty(value : int) -> void:
        __loyalty.value = value

    var __create_timestamp_ms: PBField
    func has_create_timestamp_ms() -> bool:
        if __create_timestamp_ms.value != null:
            return true
        return false
    func get_create_timestamp_ms() -> int:
        return __create_timestamp_ms.value
    func clear_create_timestamp_ms() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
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
        data[7].state = PB_SERVICE_STATE.UNFILLED
        __rebirth_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_rebirth_count(value : int) -> void:
        __rebirth_count.value = value

    var __carry_status: PBField
    func has_carry_status() -> bool:
        if __carry_status.value != null:
            return true
        return false
    func get_carry_status():
        return __carry_status.value
    func clear_carry_status() -> void:
        data[8].state = PB_SERVICE_STATE.UNFILLED
        __carry_status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_carry_status(value) -> void:
        __carry_status.value = value

    var __skill_id_list: PBField
    func get_skill_id_list() -> Array[int]:
        return __skill_id_list.value
    func clear_skill_id_list() -> void:
        data[9].state = PB_SERVICE_STATE.UNFILLED
        __skill_id_list.value.clear()
    func add_skill_id_list(value : int) -> void:
        __skill_id_list.value.append(value)

    var __grade: PBField
    func has_grade() -> bool:
        if __grade.value != null:
            return true
        return false
    func get_grade():
        return __grade.value
    func clear_grade() -> void:
        data[100].state = PB_SERVICE_STATE.UNFILLED
        __grade.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_grade(value) -> void:
        __grade.value = value

    var __saved_base_vitality: PBField
    func has_saved_base_vitality() -> bool:
        if __saved_base_vitality.value != null:
            return true
        return false
    func get_saved_base_vitality() -> int:
        return __saved_base_vitality.value
    func clear_saved_base_vitality() -> void:
        data[101].state = PB_SERVICE_STATE.UNFILLED
        __saved_base_vitality.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[102].state = PB_SERVICE_STATE.UNFILLED
        __saved_base_strength.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[103].state = PB_SERVICE_STATE.UNFILLED
        __saved_base_toughness.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[104].state = PB_SERVICE_STATE.UNFILLED
        __saved_base_dexterity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[105].state = PB_SERVICE_STATE.UNFILLED
        __raw_vitality.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[106].state = PB_SERVICE_STATE.UNFILLED
        __raw_strength.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[107].state = PB_SERVICE_STATE.UNFILLED
        __raw_toughness.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        data[108].state = PB_SERVICE_STATE.UNFILLED
        __raw_dexterity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_raw_dexterity(value : int) -> void:
        __raw_dexterity.value = value

    var __growth_baseline_hp: PBField
    func has_growth_baseline_hp() -> bool:
        if __growth_baseline_hp.value != null:
            return true
        return false
    func get_growth_baseline_hp() -> int:
        return __growth_baseline_hp.value
    func clear_growth_baseline_hp() -> void:
        data[109].state = PB_SERVICE_STATE.UNFILLED
        __growth_baseline_hp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_growth_baseline_hp(value : int) -> void:
        __growth_baseline_hp.value = value

    var __growth_baseline_attack: PBField
    func has_growth_baseline_attack() -> bool:
        if __growth_baseline_attack.value != null:
            return true
        return false
    func get_growth_baseline_attack() -> int:
        return __growth_baseline_attack.value
    func clear_growth_baseline_attack() -> void:
        data[110].state = PB_SERVICE_STATE.UNFILLED
        __growth_baseline_attack.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_growth_baseline_attack(value : int) -> void:
        __growth_baseline_attack.value = value

    var __growth_baseline_defense: PBField
    func has_growth_baseline_defense() -> bool:
        if __growth_baseline_defense.value != null:
            return true
        return false
    func get_growth_baseline_defense() -> int:
        return __growth_baseline_defense.value
    func clear_growth_baseline_defense() -> void:
        data[111].state = PB_SERVICE_STATE.UNFILLED
        __growth_baseline_defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_growth_baseline_defense(value : int) -> void:
        __growth_baseline_defense.value = value

    var __growth_baseline_agility: PBField
    func has_growth_baseline_agility() -> bool:
        if __growth_baseline_agility.value != null:
            return true
        return false
    func get_growth_baseline_agility() -> int:
        return __growth_baseline_agility.value
    func clear_growth_baseline_agility() -> void:
        data[112].state = PB_SERVICE_STATE.UNFILLED
        __growth_baseline_agility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
    func set_growth_baseline_agility(value : int) -> void:
        __growth_baseline_agility.value = value

    var __growth_baseline_level: PBField
    func has_growth_baseline_level() -> bool:
        if __growth_baseline_level.value != null:
            return true
        return false
    func get_growth_baseline_level() -> int:
        return __growth_baseline_level.value
    func clear_growth_baseline_level() -> void:
        data[113].state = PB_SERVICE_STATE.UNFILLED
        __growth_baseline_level.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_growth_baseline_level(value : int) -> void:
        __growth_baseline_level.value = value

    var __growth_attribute_id: PBField
    func has_growth_attribute_id() -> bool:
        if __growth_attribute_id.value != null:
            return true
        return false
    func get_growth_attribute_id() -> int:
        return __growth_attribute_id.value
    func clear_growth_attribute_id() -> void:
        data[114].state = PB_SERVICE_STATE.UNFILLED
        __growth_attribute_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_growth_attribute_id(value : int) -> void:
        __growth_attribute_id.value = value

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

class PetCarryStatusChange:
    extends RefCounted
    func _init():
        var service

        __pet_uuid = PBField.new("pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __pet_uuid
        data[__pet_uuid.tag] = service

        __carry_status = PBField.new("carry_status", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __carry_status
        data[__carry_status.tag] = service

    var data = {}

    var __pet_uuid: PBField
    func has_pet_uuid() -> bool:
        if __pet_uuid.value != null:
            return true
        return false
    func get_pet_uuid() -> int:
        return __pet_uuid.value
    func clear_pet_uuid() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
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
        data[2].state = PB_SERVICE_STATE.UNFILLED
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

class PetCarryStatusSetReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __change = PBField.new("change", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __change
        service.func_ref = Callable(self, "new_change")
        data[__change.tag] = service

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

    var __change: PBField
    func has_change() -> bool:
        if __change.value != null:
            return true
        return false
    func get_change() -> PetCarryStatusChange:
        return __change.value
    func clear_change() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __change.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_change() -> PetCarryStatusChange:
        __change.value = PetCarryStatusChange.new()
        return __change.value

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

        var __change_list_default: Array[PetCarryStatusChange] = []
        __change_list = PBField.new("change_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __change_list_default)
        service = PBServiceField.new()
        service.field = __change_list
        service.func_ref = Callable(self, "add_change_list")
        data[__change_list.tag] = service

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

    var __change_list: PBField
    func get_change_list() -> Array[PetCarryStatusChange]:
        return __change_list.value
    func clear_change_list() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __change_list.value.clear()
    func add_change_list() -> PetCarryStatusChange:
        var element = PetCarryStatusChange.new()
        __change_list.value.append(element)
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

class PetWarehouseDepositReq:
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

class PetWarehouseDepositRes:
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

class PetWarehouseWithdrawReq:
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

class PetWarehouseWithdrawRes:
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

class PetNickSetReq:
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

        __nick = PBField.new("nick", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __nick
        data[__nick.tag] = service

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

    var __nick: PBField
    func has_nick() -> bool:
        if __nick.value != null:
            return true
        return false
    func get_nick() -> String:
        return __nick.value
    func clear_nick() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __nick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_nick(value : String) -> void:
        __nick.value = value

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

class PetNickSetRes:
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

        __nick = PBField.new("nick", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __nick
        data[__nick.tag] = service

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

    var __nick: PBField
    func has_nick() -> bool:
        if __nick.value != null:
            return true
        return false
    func get_nick() -> String:
        return __nick.value
    func clear_nick() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __nick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_nick(value : String) -> void:
        __nick.value = value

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

class PetSkillSetReq:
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

        __slot_index = PBField.new("slot_index", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __slot_index
        data[__slot_index.tag] = service

        __skill_id = PBField.new("skill_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __skill_id
        data[__skill_id.tag] = service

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

    var __slot_index: PBField
    func has_slot_index() -> bool:
        if __slot_index.value != null:
            return true
        return false
    func get_slot_index() -> int:
        return __slot_index.value
    func clear_slot_index() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __slot_index.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_slot_index(value : int) -> void:
        __slot_index.value = value

    var __skill_id: PBField
    func has_skill_id() -> bool:
        if __skill_id.value != null:
            return true
        return false
    func get_skill_id() -> int:
        return __skill_id.value
    func clear_skill_id() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __skill_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_skill_id(value : int) -> void:
        __skill_id.value = value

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

class PetSkillSetRes:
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

        __slot_index = PBField.new("slot_index", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __slot_index
        data[__slot_index.tag] = service

        __skill_id = PBField.new("skill_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __skill_id
        data[__skill_id.tag] = service

        var __cost_result_list_default: Array[ItemCostResult] = []
        __cost_result_list = PBField.new("cost_result_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 5, true, __cost_result_list_default)
        service = PBServiceField.new()
        service.field = __cost_result_list
        service.func_ref = Callable(self, "add_cost_result_list")
        data[__cost_result_list.tag] = service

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

    var __slot_index: PBField
    func has_slot_index() -> bool:
        if __slot_index.value != null:
            return true
        return false
    func get_slot_index() -> int:
        return __slot_index.value
    func clear_slot_index() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __slot_index.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_slot_index(value : int) -> void:
        __slot_index.value = value

    var __skill_id: PBField
    func has_skill_id() -> bool:
        if __skill_id.value != null:
            return true
        return false
    func get_skill_id() -> int:
        return __skill_id.value
    func clear_skill_id() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __skill_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_skill_id(value : int) -> void:
        __skill_id.value = value

    var __cost_result_list: PBField
    func get_cost_result_list() -> Array[ItemCostResult]:
        return __cost_result_list.value
    func clear_cost_result_list() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __cost_result_list.value.clear()
    func add_cost_result_list() -> ItemCostResult:
        var element = ItemCostResult.new()
        __cost_result_list.value.append(element)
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

class CharacterPetChanged:
    extends RefCounted
    func _init():
        var service

        var __pet_record_list_default: Array[PetRecord] = []
        __pet_record_list = PBField.new("pet_record_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 1, true, __pet_record_list_default)
        service = PBServiceField.new()
        service.field = __pet_record_list
        service.func_ref = Callable(self, "add_pet_record_list")
        data[__pet_record_list.tag] = service

        var __removed_pet_uuid_list_default: Array[int] = []
        __removed_pet_uuid_list = PBField.new("removed_pet_uuid_list", PB_DATA_TYPE.UINT64, PB_RULE.REPEATED, 2, true, __removed_pet_uuid_list_default)
        service = PBServiceField.new()
        service.field = __removed_pet_uuid_list
        data[__removed_pet_uuid_list.tag] = service

    var data = {}

    var __pet_record_list: PBField
    func get_pet_record_list() -> Array[PetRecord]:
        return __pet_record_list.value
    func clear_pet_record_list() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __pet_record_list.value.clear()
    func add_pet_record_list() -> PetRecord:
        var element = PetRecord.new()
        __pet_record_list.value.append(element)
        return element

    var __removed_pet_uuid_list: PBField
    func get_removed_pet_uuid_list() -> Array[int]:
        return __removed_pet_uuid_list.value
    func clear_removed_pet_uuid_list() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __removed_pet_uuid_list.value.clear()
    func add_removed_pet_uuid_list(value : int) -> void:
        __removed_pet_uuid_list.value.append(value)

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

class CharacterTaskStepRecord:
    extends RefCounted
    func _init():
        var service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

        __started_at_ms = PBField.new("started_at_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
        service = PBServiceField.new()
        service.field = __started_at_ms
        data[__started_at_ms.tag] = service

        __completed_at_ms = PBField.new("completed_at_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
        service = PBServiceField.new()
        service.field = __completed_at_ms
        data[__completed_at_ms.tag] = service

        __reward_claimed_at_ms = PBField.new("reward_claimed_at_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
        service = PBServiceField.new()
        service.field = __reward_claimed_at_ms
        data[__reward_claimed_at_ms.tag] = service

    var data = {}

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

    var __started_at_ms: PBField
    func has_started_at_ms() -> bool:
        if __started_at_ms.value != null:
            return true
        return false
    func get_started_at_ms() -> int:
        return __started_at_ms.value
    func clear_started_at_ms() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __started_at_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
    func set_started_at_ms(value : int) -> void:
        __started_at_ms.value = value

    var __completed_at_ms: PBField
    func has_completed_at_ms() -> bool:
        if __completed_at_ms.value != null:
            return true
        return false
    func get_completed_at_ms() -> int:
        return __completed_at_ms.value
    func clear_completed_at_ms() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __completed_at_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
    func set_completed_at_ms(value : int) -> void:
        __completed_at_ms.value = value

    var __reward_claimed_at_ms: PBField
    func has_reward_claimed_at_ms() -> bool:
        if __reward_claimed_at_ms.value != null:
            return true
        return false
    func get_reward_claimed_at_ms() -> int:
        return __reward_claimed_at_ms.value
    func clear_reward_claimed_at_ms() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __reward_claimed_at_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
    func set_reward_claimed_at_ms(value : int) -> void:
        __reward_claimed_at_ms.value = value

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

class CharacterTaskRecord:
    extends RefCounted
    func _init():
        var service

        __accepted_at_ms = PBField.new("accepted_at_ms", PB_DATA_TYPE.INT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT64])
        service = PBServiceField.new()
        service.field = __accepted_at_ms
        data[__accepted_at_ms.tag] = service

        var __step_record_list_default: Array[CharacterTaskStepRecord] = []
        __step_record_list = PBField.new("step_record_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __step_record_list_default)
        service = PBServiceField.new()
        service.field = __step_record_list
        service.func_ref = Callable(self, "add_step_record_list")
        data[__step_record_list.tag] = service

    var data = {}

    var __accepted_at_ms: PBField
    func has_accepted_at_ms() -> bool:
        if __accepted_at_ms.value != null:
            return true
        return false
    func get_accepted_at_ms() -> int:
        return __accepted_at_ms.value
    func clear_accepted_at_ms() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __accepted_at_ms.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT64]
    func set_accepted_at_ms(value : int) -> void:
        __accepted_at_ms.value = value

    var __step_record_list: PBField
    func get_step_record_list() -> Array[CharacterTaskStepRecord]:
        return __step_record_list.value
    func clear_step_record_list() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __step_record_list.value.clear()
    func add_step_record_list() -> CharacterTaskStepRecord:
        var element = CharacterTaskStepRecord.new()
        __step_record_list.value.append(element)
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

class TaskAcceptReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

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

class TaskAcceptRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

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

class TaskSubmitReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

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

class TaskSubmitRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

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

class TaskStepRewardClaimReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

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

class TaskStepRewardClaimRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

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

class CharacterTaskChangedNotify:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        var __changed_task_record_map_default: Array = []
        __changed_task_record_map = PBField.new("changed_task_record_map", PB_DATA_TYPE.MAP, PB_RULE.REPEATED, 2, true, __changed_task_record_map_default)
        service = PBServiceField.new()
        service.field = __changed_task_record_map
        service.func_ref = Callable(self, "add_empty_changed_task_record_map")
        data[__changed_task_record_map.tag] = service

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

    var __changed_task_record_map: PBField
    func get_raw_changed_task_record_map():
        return __changed_task_record_map.value
    func get_changed_task_record_map():
        return PBPacker.construct_map(__changed_task_record_map.value)
    func clear_changed_task_record_map():
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __changed_task_record_map.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MAP]
    func add_empty_changed_task_record_map() -> CharacterTaskChangedNotify.map_type_changed_task_record_map:
        var element = CharacterTaskChangedNotify.map_type_changed_task_record_map.new()
        __changed_task_record_map.value.append(element)
        return element
    func add_changed_task_record_map(a_key) -> CharacterTaskRecord:
        var idx = -1
        for i in range(__changed_task_record_map.value.size()):
            if __changed_task_record_map.value[i].get_key() == a_key:
                idx = i
                break
        var element = CharacterTaskChangedNotify.map_type_changed_task_record_map.new()
        element.set_key(a_key)
        if idx != -1:
            __changed_task_record_map.value[idx] = element
        else:
            __changed_task_record_map.value.append(element)
        return element.new_value()

    class map_type_changed_task_record_map:
        extends RefCounted
        func _init():
            var service

            __key = PBField.new("key", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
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
            __key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
        func set_key(value : int) -> void:
            __key.value = value

        var __value: PBField
        func has_value() -> bool:
            if __value.value != null:
                return true
            return false
        func get_value() -> CharacterTaskRecord:
            return __value.value
        func clear_value() -> void:
            data[2].state = PB_SERVICE_STATE.UNFILLED
            __value.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        func new_value() -> CharacterTaskRecord:
            __value.value = CharacterTaskRecord.new()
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

class TaskBattleChallengeReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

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

class TaskBattleChallengeRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __task_id = PBField.new("task_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __task_id
        data[__task_id.tag] = service

        __step_id = PBField.new("step_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __step_id
        data[__step_id.tag] = service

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

    var __task_id: PBField
    func has_task_id() -> bool:
        if __task_id.value != null:
            return true
        return false
    func get_task_id() -> int:
        return __task_id.value
    func clear_task_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __task_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_task_id(value : int) -> void:
        __task_id.value = value

    var __step_id: PBField
    func has_step_id() -> bool:
        if __step_id.value != null:
            return true
        return false
    func get_step_id() -> int:
        return __step_id.value
    func clear_step_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __step_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_step_id(value : int) -> void:
        __step_id.value = value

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
    CombatEnemyGroupEnemyCountRange_Unspecified = 0,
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
    CombatCampPosition_Unspecified = 0,
    CombatCampPosition_Count = 10
}

enum CombatHitOutcome {
    CombatHitOutcome_Unspecified = 0,
    CombatHitOutcome_Hit = 1,
    CombatHitOutcome_Miss = 2,
    CombatHitOutcome_Dodge = 3
}

enum CombatKnockbackType {
    CombatKnockbackType_Unspecified = 0,
    CombatKnockbackType_AccumulatedOverkill = 1,
    CombatKnockbackType_SingleHitOverkill = 2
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

        __defense = PBField.new("defense", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
        service = PBServiceField.new()
        service.field = __defense
        data[__defense.tag] = service

        __agility = PBField.new("agility", PB_DATA_TYPE.INT32, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.INT32])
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

        __max_mp = PBField.new("max_mp", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __max_mp
        data[__max_mp.tag] = service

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
        __defense.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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
        __agility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.INT32]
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

    var __max_mp: PBField
    func has_max_mp() -> bool:
        if __max_mp.value != null:
            return true
        return false
    func get_max_mp() -> int:
        return __max_mp.value
    func clear_max_mp() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __max_mp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_max_mp(value : int) -> void:
        __max_mp.value = value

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

        __display_name = PBField.new("display_name", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __display_name
        data[__display_name.tag] = service

        __mount_pet_id = PBField.new("mount_pet_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __mount_pet_id
        data[__mount_pet_id.tag] = service

        __weapon_type = PBField.new("weapon_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 14, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __weapon_type
        data[__weapon_type.tag] = service

        __attribute = PBField.new("attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 20, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __attribute
        service.func_ref = Callable(self, "new_attribute")
        data[__attribute.tag] = service

        __equipment = PBField.new("equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 30, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __equipment
        service.func_ref = Callable(self, "new_equipment")
        data[__equipment.tag] = service

        var __skill_id_list_default: Array[int] = []
        __skill_id_list = PBField.new("skill_id_list", PB_DATA_TYPE.UINT32, PB_RULE.REPEATED, 40, true, __skill_id_list_default)
        service = PBServiceField.new()
        service.field = __skill_id_list
        data[__skill_id_list.tag] = service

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

    var __display_name: PBField
    func has_display_name() -> bool:
        if __display_name.value != null:
            return true
        return false
    func get_display_name() -> String:
        return __display_name.value
    func clear_display_name() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __display_name.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_display_name(value : String) -> void:
        __display_name.value = value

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

    var __weapon_type: PBField
    func has_weapon_type() -> bool:
        if __weapon_type.value != null:
            return true
        return false
    func get_weapon_type():
        return __weapon_type.value
    func clear_weapon_type() -> void:
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __weapon_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_weapon_type(value) -> void:
        __weapon_type.value = value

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

    var __equipment: PBField
    func has_equipment() -> bool:
        if __equipment.value != null:
            return true
        return false
    func get_equipment() -> CharacterEquipmentRecord:
        return __equipment.value
    func clear_equipment() -> void:
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_equipment() -> CharacterEquipmentRecord:
        __equipment.value = CharacterEquipmentRecord.new()
        return __equipment.value

    var __skill_id_list: PBField
    func get_skill_id_list() -> Array[int]:
        return __skill_id_list.value
    func clear_skill_id_list() -> void:
        data[40].state = PB_SERVICE_STATE.UNFILLED
        __skill_id_list.value.clear()
    func add_skill_id_list(value : int) -> void:
        __skill_id_list.value.append(value)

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

enum CombatAssetType {
    CombatAssetType_Unspecified = 0,
    CombatAssetType_HP = 1,
    CombatAssetType_MP = 2,
    CombatAssetType_Rage = 3
}

enum CombatAttributeType {
    CombatAttributeType_Unspecified = 0,
    CombatAttributeType_Attack = 1,
    CombatAttributeType_Defense = 2,
    CombatAttributeType_Agility = 3
}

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

enum CombatStatusDeltaType {
    CombatStatusDeltaType_Unspecified = 0,
    CombatStatusDeltaType_Add = 1,
    CombatStatusDeltaType_Remove = 2,
    CombatStatusDeltaType_Update = 3
}

enum CombatStatusType {
    CombatStatusType_Unspecified = 0,
    CombatStatusType_Poison = 1,
    CombatStatusType_Paralysis = 2,
    CombatStatusType_Sleep = 3,
    CombatStatusType_Stone = 4,
    CombatStatusType_Drunk = 5,
    CombatStatusType_Confusion = 6,
    CombatStatusType_Weaken = 7,
    CombatStatusType_DeepPoison = 8,
    CombatStatusType_Barrier = 9,
    CombatStatusType_NoCast = 10,
    CombatStatusType_SARS = 11,
    CombatStatusType_Dizzy = 12,
    CombatStatusType_Dragnet = 14
}

enum CombatDurationUnit {
    CombatDurationUnit_Unspecified = 0,
    CombatDurationUnit_Action = 1,
    CombatDurationUnit_Round = 2,
    CombatDurationUnit_Hit = 3,
    CombatDurationUnit_Permanent = 4
}

class CombatDuration:
    extends RefCounted
    func _init():
        var service

        __unit = PBField.new("unit", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __unit
        data[__unit.tag] = service

        __remaining = PBField.new("remaining", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __remaining
        data[__remaining.tag] = service

    var data = {}

    var __unit: PBField
    func has_unit() -> bool:
        if __unit.value != null:
            return true
        return false
    func get_unit():
        return __unit.value
    func clear_unit() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __unit.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_unit(value) -> void:
        __unit.value = value

    var __remaining: PBField
    func has_remaining() -> bool:
        if __remaining.value != null:
            return true
        return false
    func get_remaining() -> int:
        return __remaining.value
    func clear_remaining() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __remaining.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_remaining(value : int) -> void:
        __remaining.value = value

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

        __status_type = PBField.new("status_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __status_type
        data[__status_type.tag] = service

        __delta_type = PBField.new("delta_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __delta_type
        data[__delta_type.tag] = service

        __duration_after = PBField.new("duration_after", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __duration_after
        service.func_ref = Callable(self, "new_duration_after")
        data[__duration_after.tag] = service

    var data = {}

    var __status_type: PBField
    func has_status_type() -> bool:
        if __status_type.value != null:
            return true
        return false
    func get_status_type():
        return __status_type.value
    func clear_status_type() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __status_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_status_type(value) -> void:
        __status_type.value = value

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

    var __duration_after: PBField
    func has_duration_after() -> bool:
        if __duration_after.value != null:
            return true
        return false
    func get_duration_after() -> CombatDuration:
        return __duration_after.value
    func clear_duration_after() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __duration_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_duration_after() -> CombatDuration:
        __duration_after.value = CombatDuration.new()
        return __duration_after.value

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

        __outcome = PBField.new("outcome", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __outcome
        data[__outcome.tag] = service

        __critical = PBField.new("critical", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __critical
        data[__critical.tag] = service

        __guarded = PBField.new("guarded", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __guarded
        data[__guarded.tag] = service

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

    var __outcome: PBField
    func has_outcome() -> bool:
        if __outcome.value != null:
            return true
        return false
    func get_outcome():
        return __outcome.value
    func clear_outcome() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __outcome.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_outcome(value) -> void:
        __outcome.value = value

    var __critical: PBField
    func has_critical() -> bool:
        if __critical.value != null:
            return true
        return false
    func get_critical() -> bool:
        return __critical.value
    func clear_critical() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __critical.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_critical(value : bool) -> void:
        __critical.value = value

    var __guarded: PBField
    func has_guarded() -> bool:
        if __guarded.value != null:
            return true
        return false
    func get_guarded() -> bool:
        return __guarded.value
    func clear_guarded() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __guarded.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_guarded(value : bool) -> void:
        __guarded.value = value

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

        __fall_position = PBField.new("fall_position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __fall_position
        service.func_ref = Callable(self, "new_fall_position")
        data[__fall_position.tag] = service

        __return_home_before_fall = PBField.new("return_home_before_fall", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __return_home_before_fall
        data[__return_home_before_fall.tag] = service

    var data = {}

    var __fall_position: PBField
    func has_fall_position() -> bool:
        if __fall_position.value != null:
            return true
        return false
    func get_fall_position() -> CombatPosition:
        return __fall_position.value
    func clear_fall_position() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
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
        data[2].state = PB_SERVICE_STATE.UNFILLED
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

        __knockback_type = PBField.new("knockback_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __knockback_type
        data[__knockback_type.tag] = service

        __from_position = PBField.new("from_position", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __from_position
        service.func_ref = Callable(self, "new_from_position")
        data[__from_position.tag] = service

    var data = {}

    var __knockback_type: PBField
    func has_knockback_type() -> bool:
        if __knockback_type.value != null:
            return true
        return false
    func get_knockback_type():
        return __knockback_type.value
    func clear_knockback_type() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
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
        data[2].state = PB_SERVICE_STATE.UNFILLED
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

        __skill_id = PBField.new("skill_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __skill_id
        data[__skill_id.tag] = service

        __arg_target_unit = PBField.new("arg_target_unit", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __arg_target_unit
        service.func_ref = Callable(self, "new_arg_target_unit")
        data[__arg_target_unit.tag] = service

        __arg_target_camp = PBField.new("arg_target_camp", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __arg_target_camp
        data[__arg_target_camp.tag] = service

        __arg_equipment_type = PBField.new("arg_equipment_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 7, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __arg_equipment_type
        data[__arg_equipment_type.tag] = service

        __arg_equipment_uuid = PBField.new("arg_equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 8, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __arg_equipment_uuid
        data[__arg_equipment_uuid.tag] = service

        __arg_item_id = PBField.new("arg_item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 9, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __arg_item_id
        data[__arg_item_id.tag] = service

        __arg_item_uuid = PBField.new("arg_item_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __arg_item_uuid
        data[__arg_item_uuid.tag] = service

        __arg_item_count = PBField.new("arg_item_count", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __arg_item_count
        data[__arg_item_count.tag] = service

        __arg_switch_pet_uuid = PBField.new("arg_switch_pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __arg_switch_pet_uuid
        data[__arg_switch_pet_uuid.tag] = service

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

    var __skill_id: PBField
    func has_skill_id() -> bool:
        if __skill_id.value != null:
            return true
        return false
    func get_skill_id() -> int:
        return __skill_id.value
    func clear_skill_id() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __skill_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_skill_id(value : int) -> void:
        __skill_id.value = value

    var __arg_target_unit: PBField
    func has_arg_target_unit() -> bool:
        if __arg_target_unit.value != null:
            return true
        return false
    func get_arg_target_unit() -> CombatUnitKey:
        return __arg_target_unit.value
    func clear_arg_target_unit() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __arg_target_unit.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_arg_target_unit() -> CombatUnitKey:
        __arg_target_unit.value = CombatUnitKey.new()
        return __arg_target_unit.value

    var __arg_target_camp: PBField
    func has_arg_target_camp() -> bool:
        if __arg_target_camp.value != null:
            return true
        return false
    func get_arg_target_camp():
        return __arg_target_camp.value
    func clear_arg_target_camp() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __arg_target_camp.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_arg_target_camp(value) -> void:
        __arg_target_camp.value = value

    var __arg_equipment_type: PBField
    func has_arg_equipment_type() -> bool:
        if __arg_equipment_type.value != null:
            return true
        return false
    func get_arg_equipment_type():
        return __arg_equipment_type.value
    func clear_arg_equipment_type() -> void:
        data[7].state = PB_SERVICE_STATE.UNFILLED
        __arg_equipment_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_arg_equipment_type(value) -> void:
        __arg_equipment_type.value = value

    var __arg_equipment_uuid: PBField
    func has_arg_equipment_uuid() -> bool:
        if __arg_equipment_uuid.value != null:
            return true
        return false
    func get_arg_equipment_uuid() -> int:
        return __arg_equipment_uuid.value
    func clear_arg_equipment_uuid() -> void:
        data[8].state = PB_SERVICE_STATE.UNFILLED
        __arg_equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_arg_equipment_uuid(value : int) -> void:
        __arg_equipment_uuid.value = value

    var __arg_item_id: PBField
    func has_arg_item_id() -> bool:
        if __arg_item_id.value != null:
            return true
        return false
    func get_arg_item_id() -> int:
        return __arg_item_id.value
    func clear_arg_item_id() -> void:
        data[9].state = PB_SERVICE_STATE.UNFILLED
        __arg_item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_arg_item_id(value : int) -> void:
        __arg_item_id.value = value

    var __arg_item_uuid: PBField
    func has_arg_item_uuid() -> bool:
        if __arg_item_uuid.value != null:
            return true
        return false
    func get_arg_item_uuid() -> int:
        return __arg_item_uuid.value
    func clear_arg_item_uuid() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __arg_item_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_arg_item_uuid(value : int) -> void:
        __arg_item_uuid.value = value

    var __arg_item_count: PBField
    func has_arg_item_count() -> bool:
        if __arg_item_count.value != null:
            return true
        return false
    func get_arg_item_count() -> int:
        return __arg_item_count.value
    func clear_arg_item_count() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __arg_item_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_arg_item_count(value : int) -> void:
        __arg_item_count.value = value

    var __arg_switch_pet_uuid: PBField
    func has_arg_switch_pet_uuid() -> bool:
        if __arg_switch_pet_uuid.value != null:
            return true
        return false
    func get_arg_switch_pet_uuid() -> int:
        return __arg_switch_pet_uuid.value
    func clear_arg_switch_pet_uuid() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __arg_switch_pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_arg_switch_pet_uuid(value : int) -> void:
        __arg_switch_pet_uuid.value = value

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

        __hidden_changed = PBField.new("hidden_changed", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 34, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __hidden_changed
        data[__hidden_changed.tag] = service

        __hidden = PBField.new("hidden", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 35, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __hidden
        data[__hidden.tag] = service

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

    var __hidden_changed: PBField
    func has_hidden_changed() -> bool:
        if __hidden_changed.value != null:
            return true
        return false
    func get_hidden_changed() -> bool:
        return __hidden_changed.value
    func clear_hidden_changed() -> void:
        data[34].state = PB_SERVICE_STATE.UNFILLED
        __hidden_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_hidden_changed(value : bool) -> void:
        __hidden_changed.value = value

    var __hidden: PBField
    func has_hidden() -> bool:
        if __hidden.value != null:
            return true
        return false
    func get_hidden() -> bool:
        return __hidden.value
    func clear_hidden() -> void:
        data[35].state = PB_SERVICE_STATE.UNFILLED
        __hidden.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_hidden(value : bool) -> void:
        __hidden.value = value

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

enum CombatReactionType {
    CombatReactionType_Unspecified = 0,
    CombatReactionType_Vanish = 1,
    CombatReactionType_Absorb = 2,
    CombatReactionType_Reflect = 3,
    CombatReactionType_Trap = 4,
    CombatReactionType_Guardian = 5,
    CombatReactionType_Acupuncture = 6
}

enum CombatReactionPhase {
    CombatReactionPhase_Unspecified = 0,
    CombatReactionPhase_Armed = 1,
    CombatReactionPhase_Triggered = 2
}

enum CombatUnitLeaveReason {
    CombatUnitLeaveReason_Unspecified = 0,
    CombatUnitLeaveReason_Escape = 1,
    CombatUnitLeaveReason_Switch = 2,
    CombatUnitLeaveReason_Captured = 3,
    CombatUnitLeaveReason_Defeated = 4,
    CombatUnitLeaveReason_Intimidated = 5,
    CombatUnitLeaveReason_Detached = 6,
    CombatUnitLeaveReason_Abducted = 7
}

enum CombatCaptureResult {
    CombatCaptureResult_Unspecified = 0,
    CombatCaptureResult_Success = 1,
    CombatCaptureResult_Failed = 2
}

enum CombatCaptureFailureReason {
    CombatCaptureFailureReason_None = 0,
    CombatCaptureFailureReason_InvalidTarget = 1,
    CombatCaptureFailureReason_NotCapturable = 2,
    CombatCaptureFailureReason_Probability = 3,
    CombatCaptureFailureReason_Capacity = 4,
    CombatCaptureFailureReason_Persistence = 5
}

class CombatHealDetail:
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

class CombatGuardDetail:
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

class CombatStatusDetail:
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

class CombatAttributeModifierDetail:
    extends RefCounted
    func _init():
        var service

        __attribute_type = PBField.new("attribute_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __attribute_type
        data[__attribute_type.tag] = service

        __percent_modifier = PBField.new("percent_modifier", PB_DATA_TYPE.SINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32])
        service = PBServiceField.new()
        service.field = __percent_modifier
        data[__percent_modifier.tag] = service

        __enabled = PBField.new("enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __enabled
        data[__enabled.tag] = service

        __duration_after = PBField.new("duration_after", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __duration_after
        service.func_ref = Callable(self, "new_duration_after")
        data[__duration_after.tag] = service

    var data = {}

    var __attribute_type: PBField
    func has_attribute_type() -> bool:
        if __attribute_type.value != null:
            return true
        return false
    func get_attribute_type():
        return __attribute_type.value
    func clear_attribute_type() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __attribute_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_attribute_type(value) -> void:
        __attribute_type.value = value

    var __percent_modifier: PBField
    func has_percent_modifier() -> bool:
        if __percent_modifier.value != null:
            return true
        return false
    func get_percent_modifier() -> int:
        return __percent_modifier.value
    func clear_percent_modifier() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __percent_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32]
    func set_percent_modifier(value : int) -> void:
        __percent_modifier.value = value

    var __enabled: PBField
    func has_enabled() -> bool:
        if __enabled.value != null:
            return true
        return false
    func get_enabled() -> bool:
        return __enabled.value
    func clear_enabled() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_enabled(value : bool) -> void:
        __enabled.value = value

    var __duration_after: PBField
    func has_duration_after() -> bool:
        if __duration_after.value != null:
            return true
        return false
    func get_duration_after() -> CombatDuration:
        return __duration_after.value
    func clear_duration_after() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __duration_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_duration_after() -> CombatDuration:
        __duration_after.value = CombatDuration.new()
        return __duration_after.value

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

class CombatDodgeBoostDetail:
    extends RefCounted
    func _init():
        var service

        __success_threshold_inclusive = PBField.new("success_threshold_inclusive", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __success_threshold_inclusive
        data[__success_threshold_inclusive.tag] = service

        __enabled = PBField.new("enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __enabled
        data[__enabled.tag] = service

        __duration_after = PBField.new("duration_after", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __duration_after
        service.func_ref = Callable(self, "new_duration_after")
        data[__duration_after.tag] = service

    var data = {}

    var __success_threshold_inclusive: PBField
    func has_success_threshold_inclusive() -> bool:
        if __success_threshold_inclusive.value != null:
            return true
        return false
    func get_success_threshold_inclusive() -> int:
        return __success_threshold_inclusive.value
    func clear_success_threshold_inclusive() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __success_threshold_inclusive.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_success_threshold_inclusive(value : int) -> void:
        __success_threshold_inclusive.value = value

    var __enabled: PBField
    func has_enabled() -> bool:
        if __enabled.value != null:
            return true
        return false
    func get_enabled() -> bool:
        return __enabled.value
    func clear_enabled() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_enabled(value : bool) -> void:
        __enabled.value = value

    var __duration_after: PBField
    func has_duration_after() -> bool:
        if __duration_after.value != null:
            return true
        return false
    func get_duration_after() -> CombatDuration:
        return __duration_after.value
    func clear_duration_after() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __duration_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_duration_after() -> CombatDuration:
        __duration_after.value = CombatDuration.new()
        return __duration_after.value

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

enum CombatTransformationType {
    CombatTransformationType_Unspecified = 0,
    CombatTransformationType_Fox = 1,
    CombatTransformationType_Wolf = 2
}

class CombatTransformationDetail:
    extends RefCounted
    func _init():
        var service

        __transformation_type = PBField.new("transformation_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __transformation_type
        data[__transformation_type.tag] = service

        __enabled = PBField.new("enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __enabled
        data[__enabled.tag] = service

        __attack_percent_modifier = PBField.new("attack_percent_modifier", PB_DATA_TYPE.SINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32])
        service = PBServiceField.new()
        service.field = __attack_percent_modifier
        data[__attack_percent_modifier.tag] = service

        __defense_percent_modifier = PBField.new("defense_percent_modifier", PB_DATA_TYPE.SINT32, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32])
        service = PBServiceField.new()
        service.field = __defense_percent_modifier
        data[__defense_percent_modifier.tag] = service

        __agility_percent_modifier = PBField.new("agility_percent_modifier", PB_DATA_TYPE.SINT32, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32])
        service = PBServiceField.new()
        service.field = __agility_percent_modifier
        data[__agility_percent_modifier.tag] = service

        __duration_after = PBField.new("duration_after", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 6, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __duration_after
        service.func_ref = Callable(self, "new_duration_after")
        data[__duration_after.tag] = service

    var data = {}

    var __transformation_type: PBField
    func has_transformation_type() -> bool:
        if __transformation_type.value != null:
            return true
        return false
    func get_transformation_type():
        return __transformation_type.value
    func clear_transformation_type() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __transformation_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_transformation_type(value) -> void:
        __transformation_type.value = value

    var __enabled: PBField
    func has_enabled() -> bool:
        if __enabled.value != null:
            return true
        return false
    func get_enabled() -> bool:
        return __enabled.value
    func clear_enabled() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __enabled.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_enabled(value : bool) -> void:
        __enabled.value = value

    var __attack_percent_modifier: PBField
    func has_attack_percent_modifier() -> bool:
        if __attack_percent_modifier.value != null:
            return true
        return false
    func get_attack_percent_modifier() -> int:
        return __attack_percent_modifier.value
    func clear_attack_percent_modifier() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __attack_percent_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32]
    func set_attack_percent_modifier(value : int) -> void:
        __attack_percent_modifier.value = value

    var __defense_percent_modifier: PBField
    func has_defense_percent_modifier() -> bool:
        if __defense_percent_modifier.value != null:
            return true
        return false
    func get_defense_percent_modifier() -> int:
        return __defense_percent_modifier.value
    func clear_defense_percent_modifier() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __defense_percent_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32]
    func set_defense_percent_modifier(value : int) -> void:
        __defense_percent_modifier.value = value

    var __agility_percent_modifier: PBField
    func has_agility_percent_modifier() -> bool:
        if __agility_percent_modifier.value != null:
            return true
        return false
    func get_agility_percent_modifier() -> int:
        return __agility_percent_modifier.value
    func clear_agility_percent_modifier() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __agility_percent_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT32]
    func set_agility_percent_modifier(value : int) -> void:
        __agility_percent_modifier.value = value

    var __duration_after: PBField
    func has_duration_after() -> bool:
        if __duration_after.value != null:
            return true
        return false
    func get_duration_after() -> CombatDuration:
        return __duration_after.value
    func clear_duration_after() -> void:
        data[6].state = PB_SERVICE_STATE.UNFILLED
        __duration_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_duration_after() -> CombatDuration:
        __duration_after.value = CombatDuration.new()
        return __duration_after.value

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

        __success = PBField.new("success", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __success
        data[__success.tag] = service

    var data = {}

    var __success: PBField
    func has_success() -> bool:
        if __success.value != null:
            return true
        return false
    func get_success() -> bool:
        return __success.value
    func clear_success() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __success.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_success(value : bool) -> void:
        __success.value = value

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

class CombatAbductDetail:
    extends RefCounted
    func _init():
        var service

        __success = PBField.new("success", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __success
        data[__success.tag] = service

    var data = {}

    var __success: PBField
    func has_success() -> bool:
        if __success.value != null:
            return true
        return false
    func get_success() -> bool:
        return __success.value
    func clear_success() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __success.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_success(value : bool) -> void:
        __success.value = value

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

enum CombatEquipmentChangeResult {
    CombatEquipmentChangeResult_Unspecified = 0,
    CombatEquipmentChangeResult_Success = 1,
    CombatEquipmentChangeResult_Failed = 2
}

enum CombatEquipmentChangeFailureReason {
    CombatEquipmentChangeFailureReason_None = 0,
    CombatEquipmentChangeFailureReason_StateChanged = 1,
    CombatEquipmentChangeFailureReason_Persistence = 2
}

class CombatEquipmentChangedDetail:
    extends RefCounted
    func _init():
        var service

        __equipment = PBField.new("equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __equipment
        service.func_ref = Callable(self, "new_equipment")
        data[__equipment.tag] = service

        __result = PBField.new("result", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __result
        data[__result.tag] = service

        __failure_reason = PBField.new("failure_reason", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __failure_reason
        data[__failure_reason.tag] = service

        __weapon_type = PBField.new("weapon_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __weapon_type
        data[__weapon_type.tag] = service

        __attribute = PBField.new("attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 5, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __attribute
        service.func_ref = Callable(self, "new_attribute")
        data[__attribute.tag] = service

    var data = {}

    var __equipment: PBField
    func has_equipment() -> bool:
        if __equipment.value != null:
            return true
        return false
    func get_equipment() -> CharacterEquipmentRecord:
        return __equipment.value
    func clear_equipment() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_equipment() -> CharacterEquipmentRecord:
        __equipment.value = CharacterEquipmentRecord.new()
        return __equipment.value

    var __result: PBField
    func has_result() -> bool:
        if __result.value != null:
            return true
        return false
    func get_result():
        return __result.value
    func clear_result() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __result.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_result(value) -> void:
        __result.value = value

    var __failure_reason: PBField
    func has_failure_reason() -> bool:
        if __failure_reason.value != null:
            return true
        return false
    func get_failure_reason():
        return __failure_reason.value
    func clear_failure_reason() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __failure_reason.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_failure_reason(value) -> void:
        __failure_reason.value = value

    var __weapon_type: PBField
    func has_weapon_type() -> bool:
        if __weapon_type.value != null:
            return true
        return false
    func get_weapon_type():
        return __weapon_type.value
    func clear_weapon_type() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __weapon_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_weapon_type(value) -> void:
        __weapon_type.value = value

    var __attribute: PBField
    func has_attribute() -> bool:
        if __attribute.value != null:
            return true
        return false
    func get_attribute() -> CombatUnitAttribute:
        return __attribute.value
    func clear_attribute() -> void:
        data[5].state = PB_SERVICE_STATE.UNFILLED
        __attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_attribute() -> CombatUnitAttribute:
        __attribute.value = CombatUnitAttribute.new()
        return __attribute.value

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

class CombatReactionDetail:
    extends RefCounted
    func _init():
        var service

        __reaction_type = PBField.new("reaction_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __reaction_type
        data[__reaction_type.tag] = service

        __phase = PBField.new("phase", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __phase
        data[__phase.tag] = service

        __duration_after = PBField.new("duration_after", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __duration_after
        service.func_ref = Callable(self, "new_duration_after")
        data[__duration_after.tag] = service

    var data = {}

    var __reaction_type: PBField
    func has_reaction_type() -> bool:
        if __reaction_type.value != null:
            return true
        return false
    func get_reaction_type():
        return __reaction_type.value
    func clear_reaction_type() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __reaction_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_reaction_type(value) -> void:
        __reaction_type.value = value

    var __phase: PBField
    func has_phase() -> bool:
        if __phase.value != null:
            return true
        return false
    func get_phase():
        return __phase.value
    func clear_phase() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __phase.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_phase(value) -> void:
        __phase.value = value

    var __duration_after: PBField
    func has_duration_after() -> bool:
        if __duration_after.value != null:
            return true
        return false
    func get_duration_after() -> CombatDuration:
        return __duration_after.value
    func clear_duration_after() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __duration_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_duration_after() -> CombatDuration:
        __duration_after.value = CombatDuration.new()
        return __duration_after.value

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

class CombatElementReverseDetail:
    extends RefCounted
    func _init():
        var service

        __enabled = PBField.new("enabled", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __enabled
        data[__enabled.tag] = service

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

class CombatFieldAttributeDetail:
    extends RefCounted
    func _init():
        var service

        __element = PBField.new("element", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __element
        data[__element.tag] = service

        __power = PBField.new("power", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __power
        data[__power.tag] = service

        __duration_after = PBField.new("duration_after", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __duration_after
        service.func_ref = Callable(self, "new_duration_after")
        data[__duration_after.tag] = service

        __cleared = PBField.new("cleared", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __cleared
        data[__cleared.tag] = service

    var data = {}

    var __element: PBField
    func has_element() -> bool:
        if __element.value != null:
            return true
        return false
    func get_element():
        return __element.value
    func clear_element() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_element(value) -> void:
        __element.value = value

    var __power: PBField
    func has_power() -> bool:
        if __power.value != null:
            return true
        return false
    func get_power() -> int:
        return __power.value
    func clear_power() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __power.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_power(value : int) -> void:
        __power.value = value

    var __duration_after: PBField
    func has_duration_after() -> bool:
        if __duration_after.value != null:
            return true
        return false
    func get_duration_after() -> CombatDuration:
        return __duration_after.value
    func clear_duration_after() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __duration_after.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_duration_after() -> CombatDuration:
        __duration_after.value = CombatDuration.new()
        return __duration_after.value

    var __cleared: PBField
    func has_cleared() -> bool:
        if __cleared.value != null:
            return true
        return false
    func get_cleared() -> bool:
        return __cleared.value
    func clear_cleared() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __cleared.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_cleared(value : bool) -> void:
        __cleared.value = value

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

class CombatAttackElementDetail:
    extends RefCounted
    func _init():
        var service

        __element = PBField.new("element", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __element
        data[__element.tag] = service

        __power = PBField.new("power", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __power
        data[__power.tag] = service

    var data = {}

    var __element: PBField
    func has_element() -> bool:
        if __element.value != null:
            return true
        return false
    func get_element():
        return __element.value
    func clear_element() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_element(value) -> void:
        __element.value = value

    var __power: PBField
    func has_power() -> bool:
        if __power.value != null:
            return true
        return false
    func get_power() -> int:
        return __power.value
    func clear_power() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __power.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_power(value : int) -> void:
        __power.value = value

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

class CombatCaptureDetail:
    extends RefCounted
    func _init():
        var service

        __result = PBField.new("result", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __result
        data[__result.tag] = service

        __failure_reason = PBField.new("failure_reason", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __failure_reason
        data[__failure_reason.tag] = service

        __captured_pet_uuid = PBField.new("captured_pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __captured_pet_uuid
        data[__captured_pet_uuid.tag] = service

    var data = {}

    var __result: PBField
    func has_result() -> bool:
        if __result.value != null:
            return true
        return false
    func get_result():
        return __result.value
    func clear_result() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __result.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_result(value) -> void:
        __result.value = value

    var __failure_reason: PBField
    func has_failure_reason() -> bool:
        if __failure_reason.value != null:
            return true
        return false
    func get_failure_reason():
        return __failure_reason.value
    func clear_failure_reason() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __failure_reason.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_failure_reason(value) -> void:
        __failure_reason.value = value

    var __captured_pet_uuid: PBField
    func has_captured_pet_uuid() -> bool:
        if __captured_pet_uuid.value != null:
            return true
        return false
    func get_captured_pet_uuid() -> int:
        return __captured_pet_uuid.value
    func clear_captured_pet_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __captured_pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_captured_pet_uuid(value : int) -> void:
        __captured_pet_uuid.value = value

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

class CombatUnitEnterDetail:
    extends RefCounted
    func _init():
        var service

        __unit = PBField.new("unit", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __unit
        service.func_ref = Callable(self, "new_unit")
        data[__unit.tag] = service

    var data = {}

    var __unit: PBField
    func has_unit() -> bool:
        if __unit.value != null:
            return true
        return false
    func get_unit() -> CombatUnit:
        return __unit.value
    func clear_unit() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __unit.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_unit() -> CombatUnit:
        __unit.value = CombatUnit.new()
        return __unit.value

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

class CombatUnitLeaveDetail:
    extends RefCounted
    func _init():
        var service

        __reason = PBField.new("reason", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __reason
        data[__reason.tag] = service

    var data = {}

    var __reason: PBField
    func has_reason() -> bool:
        if __reason.value != null:
            return true
        return false
    func get_reason():
        return __reason.value
    func clear_reason() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __reason.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_reason(value) -> void:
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

class CombatItemUsedDetail:
    extends RefCounted
    func _init():
        var service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __item_uuid = PBField.new("item_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __item_uuid
        data[__item_uuid.tag] = service

        __count = PBField.new("count", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __count
        data[__count.tag] = service

    var data = {}

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __item_uuid: PBField
    func has_item_uuid() -> bool:
        if __item_uuid.value != null:
            return true
        return false
    func get_item_uuid() -> int:
        return __item_uuid.value
    func clear_item_uuid() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __item_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_item_uuid(value : int) -> void:
        __item_uuid.value = value

    var __count: PBField
    func has_count() -> bool:
        if __count.value != null:
            return true
        return false
    func get_count() -> int:
        return __count.value
    func clear_count() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_count(value : int) -> void:
        __count.value = value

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

class CombatVisibilityDetail:
    extends RefCounted
    func _init():
        var service

        __hidden = PBField.new("hidden", PB_DATA_TYPE.BOOL, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL])
        service = PBServiceField.new()
        service.field = __hidden
        data[__hidden.tag] = service

    var data = {}

    var __hidden: PBField
    func has_hidden() -> bool:
        if __hidden.value != null:
            return true
        return false
    func get_hidden() -> bool:
        return __hidden.value
    func clear_hidden() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __hidden.value = DEFAULT_VALUES_3[PB_DATA_TYPE.BOOL]
    func set_hidden(value : bool) -> void:
        __hidden.value = value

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

        __effect_source_unit_key = PBField.new("effect_source_unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __effect_source_unit_key
        service.func_ref = Callable(self, "new_effect_source_unit_key")
        data[__effect_source_unit_key.tag] = service

        var __affected_unit_key_list_default: Array[CombatUnitKey] = []
        __affected_unit_key_list = PBField.new("affected_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __affected_unit_key_list_default)
        service = PBServiceField.new()
        service.field = __affected_unit_key_list
        service.func_ref = Callable(self, "add_affected_unit_key_list")
        data[__affected_unit_key_list.tag] = service

        var __unit_delta_list_default: Array[CombatUnitStateDelta] = []
        __unit_delta_list = PBField.new("unit_delta_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 3, true, __unit_delta_list_default)
        service = PBServiceField.new()
        service.field = __unit_delta_list
        service.func_ref = Callable(self, "add_unit_delta_list")
        data[__unit_delta_list.tag] = service

        __damage = PBField.new("damage", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __damage
        service.func_ref = Callable(self, "new_damage")
        data[__damage.tag] = service

        __heal = PBField.new("heal", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __heal
        service.func_ref = Callable(self, "new_heal")
        data[__heal.tag] = service

        __guard = PBField.new("guard", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __guard
        service.func_ref = Callable(self, "new_guard")
        data[__guard.tag] = service

        __status = PBField.new("status", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 14, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __status
        service.func_ref = Callable(self, "new_status")
        data[__status.tag] = service

        __knockdown = PBField.new("knockdown", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 17, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __knockdown
        service.func_ref = Callable(self, "new_knockdown")
        data[__knockdown.tag] = service

        __knockback = PBField.new("knockback", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 18, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __knockback
        service.func_ref = Callable(self, "new_knockback")
        data[__knockback.tag] = service

        __escape = PBField.new("escape", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 19, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __escape
        service.func_ref = Callable(self, "new_escape")
        data[__escape.tag] = service

        __equipment_changed = PBField.new("equipment_changed", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 20, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __equipment_changed
        service.func_ref = Callable(self, "new_equipment_changed")
        data[__equipment_changed.tag] = service

        __reaction = PBField.new("reaction", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 21, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __reaction
        service.func_ref = Callable(self, "new_reaction")
        data[__reaction.tag] = service

        __element_reverse = PBField.new("element_reverse", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 22, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __element_reverse
        service.func_ref = Callable(self, "new_element_reverse")
        data[__element_reverse.tag] = service

        __field_attribute = PBField.new("field_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 23, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __field_attribute
        service.func_ref = Callable(self, "new_field_attribute")
        data[__field_attribute.tag] = service

        __attack_element = PBField.new("attack_element", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 24, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __attack_element
        service.func_ref = Callable(self, "new_attack_element")
        data[__attack_element.tag] = service

        __capture = PBField.new("capture", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 25, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __capture
        service.func_ref = Callable(self, "new_capture")
        data[__capture.tag] = service

        __unit_enter = PBField.new("unit_enter", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 26, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __unit_enter
        service.func_ref = Callable(self, "new_unit_enter")
        data[__unit_enter.tag] = service

        __unit_leave = PBField.new("unit_leave", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 27, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __unit_leave
        service.func_ref = Callable(self, "new_unit_leave")
        data[__unit_leave.tag] = service

        __item_used = PBField.new("item_used", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 28, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_used
        service.func_ref = Callable(self, "new_item_used")
        data[__item_used.tag] = service

        __attribute_modifier = PBField.new("attribute_modifier", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 29, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __attribute_modifier
        service.func_ref = Callable(self, "new_attribute_modifier")
        data[__attribute_modifier.tag] = service

        __dodge_boost = PBField.new("dodge_boost", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 30, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __dodge_boost
        service.func_ref = Callable(self, "new_dodge_boost")
        data[__dodge_boost.tag] = service

        __transformation = PBField.new("transformation", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 31, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __transformation
        service.func_ref = Callable(self, "new_transformation")
        data[__transformation.tag] = service

        __abduct = PBField.new("abduct", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 32, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __abduct
        service.func_ref = Callable(self, "new_abduct")
        data[__abduct.tag] = service

        __visibility = PBField.new("visibility", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 33, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __visibility
        service.func_ref = Callable(self, "new_visibility")
        data[__visibility.tag] = service

    var data = {}

    enum DetailCase {
        DETAIL_NOT_SET = 0,
        DAMAGE = 10,
        HEAL = 11,
        GUARD = 12,
        STATUS = 14,
        KNOCKDOWN = 17,
        KNOCKBACK = 18,
        ESCAPE = 19,
        EQUIPMENT_CHANGED = 20,
        REACTION = 21,
        ELEMENT_REVERSE = 22,
        FIELD_ATTRIBUTE = 23,
        ATTACK_ELEMENT = 24,
        CAPTURE = 25,
        UNIT_ENTER = 26,
        UNIT_LEAVE = 27,
        ITEM_USED = 28,
        ATTRIBUTE_MODIFIER = 29,
        DODGE_BOOST = 30,
        TRANSFORMATION = 31,
        ABDUCT = 32,
        VISIBILITY = 33,
    }
    var _detail_case: int = 0

    var __effect_source_unit_key: PBField
    func has_effect_source_unit_key() -> bool:
        if __effect_source_unit_key.value != null:
            return true
        return false
    func get_effect_source_unit_key() -> CombatUnitKey:
        return __effect_source_unit_key.value
    func clear_effect_source_unit_key() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __effect_source_unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_effect_source_unit_key() -> CombatUnitKey:
        __effect_source_unit_key.value = CombatUnitKey.new()
        return __effect_source_unit_key.value

    var __affected_unit_key_list: PBField
    func get_affected_unit_key_list() -> Array[CombatUnitKey]:
        return __affected_unit_key_list.value
    func clear_affected_unit_key_list() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __affected_unit_key_list.value.clear()
    func add_affected_unit_key_list() -> CombatUnitKey:
        var element = CombatUnitKey.new()
        __affected_unit_key_list.value.append(element)
        return element

    var __unit_delta_list: PBField
    func get_unit_delta_list() -> Array[CombatUnitStateDelta]:
        return __unit_delta_list.value
    func clear_unit_delta_list() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __unit_delta_list.value.clear()
    func add_unit_delta_list() -> CombatUnitStateDelta:
        var element = CombatUnitStateDelta.new()
        __unit_delta_list.value.append(element)
        return element

    var __damage: PBField
    func has_damage() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_damage() -> CombatDamageDetail:
        return __damage.value
    func clear_damage() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_damage() -> CombatDamageDetail:
        data[10].state = PB_SERVICE_STATE.FILLED
        _detail_case = 10
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __damage.value = CombatDamageDetail.new()
        return __damage.value

    var __heal: PBField
    func has_heal() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_heal() -> CombatHealDetail:
        return __heal.value
    func clear_heal() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_heal() -> CombatHealDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _detail_case = 11
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = CombatHealDetail.new()
        return __heal.value

    var __guard: PBField
    func has_guard() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_guard() -> CombatGuardDetail:
        return __guard.value
    func clear_guard() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_guard() -> CombatGuardDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _detail_case = 12
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = CombatGuardDetail.new()
        return __guard.value

    var __status: PBField
    func has_status() -> bool:
        return data[14].state == PB_SERVICE_STATE.FILLED
    func get_status() -> CombatStatusDetail:
        return __status.value
    func clear_status() -> void:
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_status() -> CombatStatusDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        data[14].state = PB_SERVICE_STATE.FILLED
        _detail_case = 14
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __status.value = CombatStatusDetail.new()
        return __status.value

    var __knockdown: PBField
    func has_knockdown() -> bool:
        return data[17].state == PB_SERVICE_STATE.FILLED
    func get_knockdown() -> CombatKnockdownDetail:
        return __knockdown.value
    func clear_knockdown() -> void:
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_knockdown() -> CombatKnockdownDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        data[17].state = PB_SERVICE_STATE.FILLED
        _detail_case = 17
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = CombatKnockdownDetail.new()
        return __knockdown.value

    var __knockback: PBField
    func has_knockback() -> bool:
        return data[18].state == PB_SERVICE_STATE.FILLED
    func get_knockback() -> CombatKnockbackDetail:
        return __knockback.value
    func clear_knockback() -> void:
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_knockback() -> CombatKnockbackDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        data[18].state = PB_SERVICE_STATE.FILLED
        _detail_case = 18
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = CombatKnockbackDetail.new()
        return __knockback.value

    var __escape: PBField
    func has_escape() -> bool:
        return data[19].state == PB_SERVICE_STATE.FILLED
    func get_escape() -> CombatEscapeDetail:
        return __escape.value
    func clear_escape() -> void:
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_escape() -> CombatEscapeDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        data[19].state = PB_SERVICE_STATE.FILLED
        _detail_case = 19
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = CombatEscapeDetail.new()
        return __escape.value

    var __equipment_changed: PBField
    func has_equipment_changed() -> bool:
        return data[20].state == PB_SERVICE_STATE.FILLED
    func get_equipment_changed() -> CombatEquipmentChangedDetail:
        return __equipment_changed.value
    func clear_equipment_changed() -> void:
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_equipment_changed() -> CombatEquipmentChangedDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        data[20].state = PB_SERVICE_STATE.FILLED
        _detail_case = 20
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = CombatEquipmentChangedDetail.new()
        return __equipment_changed.value

    var __reaction: PBField
    func has_reaction() -> bool:
        return data[21].state == PB_SERVICE_STATE.FILLED
    func get_reaction() -> CombatReactionDetail:
        return __reaction.value
    func clear_reaction() -> void:
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_reaction() -> CombatReactionDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        data[21].state = PB_SERVICE_STATE.FILLED
        _detail_case = 21
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = CombatReactionDetail.new()
        return __reaction.value

    var __element_reverse: PBField
    func has_element_reverse() -> bool:
        return data[22].state == PB_SERVICE_STATE.FILLED
    func get_element_reverse() -> CombatElementReverseDetail:
        return __element_reverse.value
    func clear_element_reverse() -> void:
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_element_reverse() -> CombatElementReverseDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        data[22].state = PB_SERVICE_STATE.FILLED
        _detail_case = 22
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = CombatElementReverseDetail.new()
        return __element_reverse.value

    var __field_attribute: PBField
    func has_field_attribute() -> bool:
        return data[23].state == PB_SERVICE_STATE.FILLED
    func get_field_attribute() -> CombatFieldAttributeDetail:
        return __field_attribute.value
    func clear_field_attribute() -> void:
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_field_attribute() -> CombatFieldAttributeDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        data[23].state = PB_SERVICE_STATE.FILLED
        _detail_case = 23
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = CombatFieldAttributeDetail.new()
        return __field_attribute.value

    var __attack_element: PBField
    func has_attack_element() -> bool:
        return data[24].state == PB_SERVICE_STATE.FILLED
    func get_attack_element() -> CombatAttackElementDetail:
        return __attack_element.value
    func clear_attack_element() -> void:
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_attack_element() -> CombatAttackElementDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        data[24].state = PB_SERVICE_STATE.FILLED
        _detail_case = 24
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = CombatAttackElementDetail.new()
        return __attack_element.value

    var __capture: PBField
    func has_capture() -> bool:
        return data[25].state == PB_SERVICE_STATE.FILLED
    func get_capture() -> CombatCaptureDetail:
        return __capture.value
    func clear_capture() -> void:
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_capture() -> CombatCaptureDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        data[25].state = PB_SERVICE_STATE.FILLED
        _detail_case = 25
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = CombatCaptureDetail.new()
        return __capture.value

    var __unit_enter: PBField
    func has_unit_enter() -> bool:
        return data[26].state == PB_SERVICE_STATE.FILLED
    func get_unit_enter() -> CombatUnitEnterDetail:
        return __unit_enter.value
    func clear_unit_enter() -> void:
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_unit_enter() -> CombatUnitEnterDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        data[26].state = PB_SERVICE_STATE.FILLED
        _detail_case = 26
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = CombatUnitEnterDetail.new()
        return __unit_enter.value

    var __unit_leave: PBField
    func has_unit_leave() -> bool:
        return data[27].state == PB_SERVICE_STATE.FILLED
    func get_unit_leave() -> CombatUnitLeaveDetail:
        return __unit_leave.value
    func clear_unit_leave() -> void:
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_unit_leave() -> CombatUnitLeaveDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        data[27].state = PB_SERVICE_STATE.FILLED
        _detail_case = 27
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = CombatUnitLeaveDetail.new()
        return __unit_leave.value

    var __item_used: PBField
    func has_item_used() -> bool:
        return data[28].state == PB_SERVICE_STATE.FILLED
    func get_item_used() -> CombatItemUsedDetail:
        return __item_used.value
    func clear_item_used() -> void:
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_used() -> CombatItemUsedDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        data[28].state = PB_SERVICE_STATE.FILLED
        _detail_case = 28
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = CombatItemUsedDetail.new()
        return __item_used.value

    var __attribute_modifier: PBField
    func has_attribute_modifier() -> bool:
        return data[29].state == PB_SERVICE_STATE.FILLED
    func get_attribute_modifier() -> CombatAttributeModifierDetail:
        return __attribute_modifier.value
    func clear_attribute_modifier() -> void:
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_attribute_modifier() -> CombatAttributeModifierDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        data[29].state = PB_SERVICE_STATE.FILLED
        _detail_case = 29
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = CombatAttributeModifierDetail.new()
        return __attribute_modifier.value

    var __dodge_boost: PBField
    func has_dodge_boost() -> bool:
        return data[30].state == PB_SERVICE_STATE.FILLED
    func get_dodge_boost() -> CombatDodgeBoostDetail:
        return __dodge_boost.value
    func clear_dodge_boost() -> void:
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_dodge_boost() -> CombatDodgeBoostDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        data[30].state = PB_SERVICE_STATE.FILLED
        _detail_case = 30
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = CombatDodgeBoostDetail.new()
        return __dodge_boost.value

    var __transformation: PBField
    func has_transformation() -> bool:
        return data[31].state == PB_SERVICE_STATE.FILLED
    func get_transformation() -> CombatTransformationDetail:
        return __transformation.value
    func clear_transformation() -> void:
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_transformation() -> CombatTransformationDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        data[31].state = PB_SERVICE_STATE.FILLED
        _detail_case = 31
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = CombatTransformationDetail.new()
        return __transformation.value

    var __abduct: PBField
    func has_abduct() -> bool:
        return data[32].state == PB_SERVICE_STATE.FILLED
    func get_abduct() -> CombatAbductDetail:
        return __abduct.value
    func clear_abduct() -> void:
        data[32].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_abduct() -> CombatAbductDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        data[32].state = PB_SERVICE_STATE.FILLED
        _detail_case = 32
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = CombatAbductDetail.new()
        return __abduct.value

    var __visibility: PBField
    func has_visibility() -> bool:
        return data[33].state == PB_SERVICE_STATE.FILLED
    func get_visibility() -> CombatVisibilityDetail:
        return __visibility.value
    func clear_visibility() -> void:
        data[33].state = PB_SERVICE_STATE.UNFILLED
        __visibility.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_visibility() -> CombatVisibilityDetail:
        __damage.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __heal.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __guard.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __status.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[14].state = PB_SERVICE_STATE.UNFILLED
        __knockdown.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[17].state = PB_SERVICE_STATE.UNFILLED
        __knockback.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[18].state = PB_SERVICE_STATE.UNFILLED
        __escape.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[19].state = PB_SERVICE_STATE.UNFILLED
        __equipment_changed.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[20].state = PB_SERVICE_STATE.UNFILLED
        __reaction.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[21].state = PB_SERVICE_STATE.UNFILLED
        __element_reverse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[22].state = PB_SERVICE_STATE.UNFILLED
        __field_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[23].state = PB_SERVICE_STATE.UNFILLED
        __attack_element.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[24].state = PB_SERVICE_STATE.UNFILLED
        __capture.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[25].state = PB_SERVICE_STATE.UNFILLED
        __unit_enter.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[26].state = PB_SERVICE_STATE.UNFILLED
        __unit_leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[27].state = PB_SERVICE_STATE.UNFILLED
        __item_used.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[28].state = PB_SERVICE_STATE.UNFILLED
        __attribute_modifier.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[29].state = PB_SERVICE_STATE.UNFILLED
        __dodge_boost.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[30].state = PB_SERVICE_STATE.UNFILLED
        __transformation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __abduct.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[32].state = PB_SERVICE_STATE.UNFILLED
        data[33].state = PB_SERVICE_STATE.FILLED
        _detail_case = 33
        __visibility.value = CombatVisibilityDetail.new()
        return __visibility.value

    func get_detail_case() -> int:
        return _detail_case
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

enum CombatActionCause {
    CombatActionCause_Unspecified = 0,
    CombatActionCause_Active = 1,
    CombatActionCause_Counter = 2,
    CombatActionCause_Status = 3,
    CombatActionCause_Passive = 4
}

class CombatActionStep:
    extends RefCounted
    func _init():
        var service

        __cause = PBField.new("cause", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __cause
        data[__cause.tag] = service

        __skill_id = PBField.new("skill_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __skill_id
        data[__skill_id.tag] = service

        __actor_unit_key = PBField.new("actor_unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __actor_unit_key
        service.func_ref = Callable(self, "new_actor_unit_key")
        data[__actor_unit_key.tag] = service

        var __action_target_unit_key_list_default: Array[CombatUnitKey] = []
        __action_target_unit_key_list = PBField.new("action_target_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 4, true, __action_target_unit_key_list_default)
        service = PBServiceField.new()
        service.field = __action_target_unit_key_list
        service.func_ref = Callable(self, "add_action_target_unit_key_list")
        data[__action_target_unit_key_list.tag] = service

        var __effect_list_default: Array[CombatEffect] = []
        __effect_list = PBField.new("effect_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 20, true, __effect_list_default)
        service = PBServiceField.new()
        service.field = __effect_list
        service.func_ref = Callable(self, "add_effect_list")
        data[__effect_list.tag] = service

    var data = {}

    var __cause: PBField
    func has_cause() -> bool:
        if __cause.value != null:
            return true
        return false
    func get_cause():
        return __cause.value
    func clear_cause() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __cause.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_cause(value) -> void:
        __cause.value = value

    var __skill_id: PBField
    func has_skill_id() -> bool:
        if __skill_id.value != null:
            return true
        return false
    func get_skill_id() -> int:
        return __skill_id.value
    func clear_skill_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __skill_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_skill_id(value : int) -> void:
        __skill_id.value = value

    var __actor_unit_key: PBField
    func has_actor_unit_key() -> bool:
        if __actor_unit_key.value != null:
            return true
        return false
    func get_actor_unit_key() -> CombatUnitKey:
        return __actor_unit_key.value
    func clear_actor_unit_key() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __actor_unit_key.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_actor_unit_key() -> CombatUnitKey:
        __actor_unit_key.value = CombatUnitKey.new()
        return __actor_unit_key.value

    var __action_target_unit_key_list: PBField
    func get_action_target_unit_key_list() -> Array[CombatUnitKey]:
        return __action_target_unit_key_list.value
    func clear_action_target_unit_key_list() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __action_target_unit_key_list.value.clear()
    func add_action_target_unit_key_list() -> CombatUnitKey:
        var element = CombatUnitKey.new()
        __action_target_unit_key_list.value.append(element)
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

        var __declared_source_unit_key_list_default: Array[CombatUnitKey] = []
        __declared_source_unit_key_list = PBField.new("declared_source_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 1, true, __declared_source_unit_key_list_default)
        service = PBServiceField.new()
        service.field = __declared_source_unit_key_list
        service.func_ref = Callable(self, "add_declared_source_unit_key_list")
        data[__declared_source_unit_key_list.tag] = service

        var __declared_target_unit_key_list_default: Array[CombatUnitKey] = []
        __declared_target_unit_key_list = PBField.new("declared_target_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __declared_target_unit_key_list_default)
        service = PBServiceField.new()
        service.field = __declared_target_unit_key_list
        service.func_ref = Callable(self, "add_declared_target_unit_key_list")
        data[__declared_target_unit_key_list.tag] = service

        var __action_step_list_default: Array[CombatActionStep] = []
        __action_step_list = PBField.new("action_step_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __action_step_list_default)
        service = PBServiceField.new()
        service.field = __action_step_list
        service.func_ref = Callable(self, "add_action_step_list")
        data[__action_step_list.tag] = service

    var data = {}

    var __declared_source_unit_key_list: PBField
    func get_declared_source_unit_key_list() -> Array[CombatUnitKey]:
        return __declared_source_unit_key_list.value
    func clear_declared_source_unit_key_list() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __declared_source_unit_key_list.value.clear()
    func add_declared_source_unit_key_list() -> CombatUnitKey:
        var element = CombatUnitKey.new()
        __declared_source_unit_key_list.value.append(element)
        return element

    var __declared_target_unit_key_list: PBField
    func get_declared_target_unit_key_list() -> Array[CombatUnitKey]:
        return __declared_target_unit_key_list.value
    func clear_declared_target_unit_key_list() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __declared_target_unit_key_list.value.clear()
    func add_declared_target_unit_key_list() -> CombatUnitKey:
        var element = CombatUnitKey.new()
        __declared_target_unit_key_list.value.append(element)
        return element

    var __action_step_list: PBField
    func get_action_step_list() -> Array[CombatActionStep]:
        return __action_step_list.value
    func clear_action_step_list() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __action_step_list.value.clear()
    func add_action_step_list() -> CombatActionStep:
        var element = CombatActionStep.new()
        __action_step_list.value.append(element)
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

enum CombatBattleResult {
    CombatBattleResult_Unspecified = 0,
    CombatBattleResult_InitiatorWin = 1,
    CombatBattleResult_DefenderWin = 2
}

class CombatSettlementExpReward:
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

class CombatSettlementDuelPointChange:
    extends RefCounted
    func _init():
        var service

        __unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __unit_key
        service.func_ref = Callable(self, "new_unit_key")
        data[__unit_key.tag] = service

        __delta = PBField.new("delta", PB_DATA_TYPE.SINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.SINT64])
        service = PBServiceField.new()
        service.field = __delta
        data[__delta.tag] = service

        __after = PBField.new("after", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __after
        data[__after.tag] = service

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

    var __delta: PBField
    func has_delta() -> bool:
        if __delta.value != null:
            return true
        return false
    func get_delta() -> int:
        return __delta.value
    func clear_delta() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __delta.value = DEFAULT_VALUES_3[PB_DATA_TYPE.SINT64]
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

class CombatSettlementItemReward:
    extends RefCounted
    func _init():
        var service

        __unit_key = PBField.new("unit_key", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __unit_key
        service.func_ref = Callable(self, "new_unit_key")
        data[__unit_key.tag] = service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __count = PBField.new("count", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __count
        data[__count.tag] = service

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

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __count: PBField
    func has_count() -> bool:
        if __count.value != null:
            return true
        return false
    func get_count() -> int:
        return __count.value
    func clear_count() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_count(value : int) -> void:
        __count.value = value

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

        __battle_result = PBField.new("battle_result", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __battle_result
        data[__battle_result.tag] = service

        var __exp_reward_list_default: Array[CombatSettlementExpReward] = []
        __exp_reward_list = PBField.new("exp_reward_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __exp_reward_list_default)
        service = PBServiceField.new()
        service.field = __exp_reward_list
        service.func_ref = Callable(self, "add_exp_reward_list")
        data[__exp_reward_list.tag] = service

        __duel_point_change = PBField.new("duel_point_change", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __duel_point_change
        service.func_ref = Callable(self, "new_duel_point_change")
        data[__duel_point_change.tag] = service

        var __item_reward_list_default: Array[CombatSettlementItemReward] = []
        __item_reward_list = PBField.new("item_reward_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 4, true, __item_reward_list_default)
        service = PBServiceField.new()
        service.field = __item_reward_list
        service.func_ref = Callable(self, "add_item_reward_list")
        data[__item_reward_list.tag] = service

    var data = {}

    var __battle_result: PBField
    func has_battle_result() -> bool:
        if __battle_result.value != null:
            return true
        return false
    func get_battle_result():
        return __battle_result.value
    func clear_battle_result() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __battle_result.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_battle_result(value) -> void:
        __battle_result.value = value

    var __exp_reward_list: PBField
    func get_exp_reward_list() -> Array[CombatSettlementExpReward]:
        return __exp_reward_list.value
    func clear_exp_reward_list() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __exp_reward_list.value.clear()
    func add_exp_reward_list() -> CombatSettlementExpReward:
        var element = CombatSettlementExpReward.new()
        __exp_reward_list.value.append(element)
        return element

    var __duel_point_change: PBField
    func has_duel_point_change() -> bool:
        if __duel_point_change.value != null:
            return true
        return false
    func get_duel_point_change() -> CombatSettlementDuelPointChange:
        return __duel_point_change.value
    func clear_duel_point_change() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __duel_point_change.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_duel_point_change() -> CombatSettlementDuelPointChange:
        __duel_point_change.value = CombatSettlementDuelPointChange.new()
        return __duel_point_change.value

    var __item_reward_list: PBField
    func get_item_reward_list() -> Array[CombatSettlementItemReward]:
        return __item_reward_list.value
    func clear_item_reward_list() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __item_reward_list.value.clear()
    func add_item_reward_list() -> CombatSettlementItemReward:
        var element = CombatSettlementItemReward.new()
        __item_reward_list.value.append(element)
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

        __recipient_character_uuid = PBField.new("recipient_character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __recipient_character_uuid
        data[__recipient_character_uuid.tag] = service

        var __event_list_default: Array[CombatEvent] = []
        __event_list = PBField.new("event_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 10, true, __event_list_default)
        service = PBServiceField.new()
        service.field = __event_list
        service.func_ref = Callable(self, "add_event_list")
        data[__event_list.tag] = service

        var __next_round_auto_action_unit_key_list_default: Array[CombatUnitKey] = []
        __next_round_auto_action_unit_key_list = PBField.new("next_round_auto_action_unit_key_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 11, true, __next_round_auto_action_unit_key_list_default)
        service = PBServiceField.new()
        service.field = __next_round_auto_action_unit_key_list
        service.func_ref = Callable(self, "add_next_round_auto_action_unit_key_list")
        data[__next_round_auto_action_unit_key_list.tag] = service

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

    var __recipient_character_uuid: PBField
    func has_recipient_character_uuid() -> bool:
        if __recipient_character_uuid.value != null:
            return true
        return false
    func get_recipient_character_uuid() -> int:
        return __recipient_character_uuid.value
    func clear_recipient_character_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __recipient_character_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_recipient_character_uuid(value : int) -> void:
        __recipient_character_uuid.value = value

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

    var __next_round_auto_action_unit_key_list: PBField
    func get_next_round_auto_action_unit_key_list() -> Array[CombatUnitKey]:
        return __next_round_auto_action_unit_key_list.value
    func clear_next_round_auto_action_unit_key_list() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __next_round_auto_action_unit_key_list.value.clear()
    func add_next_round_auto_action_unit_key_list() -> CombatUnitKey:
        var element = CombatUnitKey.new()
        __next_round_auto_action_unit_key_list.value.append(element)
        return element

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

class CharacterEquipmentReplaceReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __equipment_type = PBField.new("equipment_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __equipment_type
        data[__equipment_type.tag] = service

        __equipment_uuid = PBField.new("equipment_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __equipment_uuid
        data[__equipment_uuid.tag] = service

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

    var __equipment_type: PBField
    func has_equipment_type() -> bool:
        if __equipment_type.value != null:
            return true
        return false
    func get_equipment_type():
        return __equipment_type.value
    func clear_equipment_type() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __equipment_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_equipment_type(value) -> void:
        __equipment_type.value = value

    var __equipment_uuid: PBField
    func has_equipment_uuid() -> bool:
        if __equipment_uuid.value != null:
            return true
        return false
    func get_equipment_uuid() -> int:
        return __equipment_uuid.value
    func clear_equipment_uuid() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __equipment_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_equipment_uuid(value : int) -> void:
        __equipment_uuid.value = value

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

class CharacterEquipmentReplaceRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __equipment_type = PBField.new("equipment_type", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __equipment_type
        data[__equipment_type.tag] = service

        __item_bag = PBField.new("item_bag", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_bag
        service.func_ref = Callable(self, "new_item_bag")
        data[__item_bag.tag] = service

        __equipment = PBField.new("equipment", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __equipment
        service.func_ref = Callable(self, "new_equipment")
        data[__equipment.tag] = service

        __effective_attribute = PBField.new("effective_attribute", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __effective_attribute
        service.func_ref = Callable(self, "new_effective_attribute")
        data[__effective_attribute.tag] = service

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

    var __equipment_type: PBField
    func has_equipment_type() -> bool:
        if __equipment_type.value != null:
            return true
        return false
    func get_equipment_type():
        return __equipment_type.value
    func clear_equipment_type() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __equipment_type.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_equipment_type(value) -> void:
        __equipment_type.value = value

    var __item_bag: PBField
    func has_item_bag() -> bool:
        if __item_bag.value != null:
            return true
        return false
    func get_item_bag() -> ItemContainerRecord:
        return __item_bag.value
    func clear_item_bag() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __item_bag.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_bag() -> ItemContainerRecord:
        __item_bag.value = ItemContainerRecord.new()
        return __item_bag.value

    var __equipment: PBField
    func has_equipment() -> bool:
        if __equipment.value != null:
            return true
        return false
    func get_equipment() -> EquipmentRecord:
        return __equipment.value
    func clear_equipment() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __equipment.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_equipment() -> EquipmentRecord:
        __equipment.value = EquipmentRecord.new()
        return __equipment.value

    var __effective_attribute: PBField
    func has_effective_attribute() -> bool:
        if __effective_attribute.value != null:
            return true
        return false
    func get_effective_attribute() -> CharacterEffectiveAttribute:
        return __effective_attribute.value
    func clear_effective_attribute() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __effective_attribute.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_effective_attribute() -> CharacterEffectiveAttribute:
        __effective_attribute.value = CharacterEffectiveAttribute.new()
        return __effective_attribute.value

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

class GMItemAddCommand:
    extends RefCounted
    func _init():
        var service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __count = PBField.new("count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __count
        data[__count.tag] = service

    var data = {}

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __count: PBField
    func has_count() -> bool:
        if __count.value != null:
            return true
        return false
    func get_count() -> int:
        return __count.value
    func clear_count() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_count(value : int) -> void:
        __count.value = value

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

class GMItemAddResult:
    extends RefCounted
    func _init():
        var service

        __item_id = PBField.new("item_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __item_id
        data[__item_id.tag] = service

        __added_count = PBField.new("added_count", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __added_count
        data[__added_count.tag] = service

    var data = {}

    var __item_id: PBField
    func has_item_id() -> bool:
        if __item_id.value != null:
            return true
        return false
    func get_item_id() -> int:
        return __item_id.value
    func clear_item_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __item_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_item_id(value : int) -> void:
        __item_id.value = value

    var __added_count: PBField
    func has_added_count() -> bool:
        if __added_count.value != null:
            return true
        return false
    func get_added_count() -> int:
        return __added_count.value
    func clear_added_count() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __added_count.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_added_count(value : int) -> void:
        __added_count.value = value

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

class GMPetAddCommand:
    extends RefCounted
    func _init():
        var service

        __pet_id = PBField.new("pet_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __pet_id
        data[__pet_id.tag] = service

        __pet_grade = PBField.new("pet_grade", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __pet_grade
        data[__pet_grade.tag] = service

        __level = PBField.new("level", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __level
        data[__level.tag] = service

    var data = {}

    var __pet_id: PBField
    func has_pet_id() -> bool:
        if __pet_id.value != null:
            return true
        return false
    func get_pet_id() -> int:
        return __pet_id.value
    func clear_pet_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __pet_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_pet_id(value : int) -> void:
        __pet_id.value = value

    var __pet_grade: PBField
    func has_pet_grade() -> bool:
        if __pet_grade.value != null:
            return true
        return false
    func get_pet_grade():
        return __pet_grade.value
    func clear_pet_grade() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __pet_grade.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_pet_grade(value) -> void:
        __pet_grade.value = value

    var __level: PBField
    func has_level() -> bool:
        if __level.value != null:
            return true
        return false
    func get_level() -> int:
        return __level.value
    func clear_level() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __level.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_level(value : int) -> void:
        __level.value = value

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

class GMPetAddResult:
    extends RefCounted
    func _init():
        var service

        __pet_uuid = PBField.new("pet_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __pet_uuid
        data[__pet_uuid.tag] = service

        __pet_id = PBField.new("pet_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __pet_id
        data[__pet_id.tag] = service

        __pet_grade = PBField.new("pet_grade", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __pet_grade
        data[__pet_grade.tag] = service

    var data = {}

    var __pet_uuid: PBField
    func has_pet_uuid() -> bool:
        if __pet_uuid.value != null:
            return true
        return false
    func get_pet_uuid() -> int:
        return __pet_uuid.value
    func clear_pet_uuid() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __pet_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_pet_uuid(value : int) -> void:
        __pet_uuid.value = value

    var __pet_id: PBField
    func has_pet_id() -> bool:
        if __pet_id.value != null:
            return true
        return false
    func get_pet_id() -> int:
        return __pet_id.value
    func clear_pet_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __pet_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_pet_id(value : int) -> void:
        __pet_id.value = value

    var __pet_grade: PBField
    func has_pet_grade() -> bool:
        if __pet_grade.value != null:
            return true
        return false
    func get_pet_grade():
        return __pet_grade.value
    func clear_pet_grade() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __pet_grade.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_pet_grade(value) -> void:
        __pet_grade.value = value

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

class GMSystemMailAddCommand:
    extends RefCounted
    func _init():
        var service

        __title = PBField.new("title", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __title
        data[__title.tag] = service

        __content = PBField.new("content", PB_DATA_TYPE.STRING, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.STRING])
        service = PBServiceField.new()
        service.field = __content
        data[__content.tag] = service

    var data = {}

    var __title: PBField
    func has_title() -> bool:
        if __title.value != null:
            return true
        return false
    func get_title() -> String:
        return __title.value
    func clear_title() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __title.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_title(value : String) -> void:
        __title.value = value

    var __content: PBField
    func has_content() -> bool:
        if __content.value != null:
            return true
        return false
    func get_content() -> String:
        return __content.value
    func clear_content() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __content.value = DEFAULT_VALUES_3[PB_DATA_TYPE.STRING]
    func set_content(value : String) -> void:
        __content.value = value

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

class GMSystemMailAddResult:
    extends RefCounted
    func _init():
        var service

        __mail_uuid = PBField.new("mail_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __mail_uuid
        data[__mail_uuid.tag] = service

    var data = {}

    var __mail_uuid: PBField
    func has_mail_uuid() -> bool:
        if __mail_uuid.value != null:
            return true
        return false
    func get_mail_uuid() -> int:
        return __mail_uuid.value
    func clear_mail_uuid() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __mail_uuid.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64]
    func set_mail_uuid(value : int) -> void:
        __mail_uuid.value = value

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

class GMCommandReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __item_add = PBField.new("item_add", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_add
        service.func_ref = Callable(self, "new_item_add")
        data[__item_add.tag] = service

        __pet_add = PBField.new("pet_add", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __pet_add
        service.func_ref = Callable(self, "new_pet_add")
        data[__pet_add.tag] = service

        __mail_add = PBField.new("mail_add", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __mail_add
        service.func_ref = Callable(self, "new_mail_add")
        data[__mail_add.tag] = service

    var data = {}

    enum CommandCase {
        COMMAND_NOT_SET = 0,
        ITEM_ADD = 10,
        PET_ADD = 11,
        MAIL_ADD = 12,
    }
    var _command_case: int = 0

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

    var __item_add: PBField
    func has_item_add() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_item_add() -> GMItemAddCommand:
        return __item_add.value
    func clear_item_add() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __item_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_add() -> GMItemAddCommand:
        data[10].state = PB_SERVICE_STATE.FILLED
        _command_case = 10
        __pet_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __mail_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __item_add.value = GMItemAddCommand.new()
        return __item_add.value

    var __pet_add: PBField
    func has_pet_add() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_pet_add() -> GMPetAddCommand:
        return __pet_add.value
    func clear_pet_add() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __pet_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_pet_add() -> GMPetAddCommand:
        __item_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _command_case = 11
        __mail_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __pet_add.value = GMPetAddCommand.new()
        return __pet_add.value

    var __mail_add: PBField
    func has_mail_add() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_mail_add() -> GMSystemMailAddCommand:
        return __mail_add.value
    func clear_mail_add() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __mail_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_mail_add() -> GMSystemMailAddCommand:
        __item_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __pet_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _command_case = 12
        __mail_add.value = GMSystemMailAddCommand.new()
        return __mail_add.value

    func get_command_case() -> int:
        return _command_case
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

class GMCommandRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __item_add = PBField.new("item_add", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_add
        service.func_ref = Callable(self, "new_item_add")
        data[__item_add.tag] = service

        __pet_add = PBField.new("pet_add", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __pet_add
        service.func_ref = Callable(self, "new_pet_add")
        data[__pet_add.tag] = service

        __mail_add = PBField.new("mail_add", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __mail_add
        service.func_ref = Callable(self, "new_mail_add")
        data[__mail_add.tag] = service

    var data = {}

    enum ResultCase {
        RESULT_NOT_SET = 0,
        ITEM_ADD = 10,
        PET_ADD = 11,
        MAIL_ADD = 12,
    }
    var _result_case: int = 0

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

    var __item_add: PBField
    func has_item_add() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_item_add() -> GMItemAddResult:
        return __item_add.value
    func clear_item_add() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __item_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_add() -> GMItemAddResult:
        data[10].state = PB_SERVICE_STATE.FILLED
        _result_case = 10
        __pet_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __mail_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __item_add.value = GMItemAddResult.new()
        return __item_add.value

    var __pet_add: PBField
    func has_pet_add() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_pet_add() -> GMPetAddResult:
        return __pet_add.value
    func clear_pet_add() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __pet_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_pet_add() -> GMPetAddResult:
        __item_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _result_case = 11
        __mail_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __pet_add.value = GMPetAddResult.new()
        return __pet_add.value

    var __mail_add: PBField
    func has_mail_add() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_mail_add() -> GMSystemMailAddResult:
        return __mail_add.value
    func clear_mail_add() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __mail_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_mail_add() -> GMSystemMailAddResult:
        __item_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __pet_add.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _result_case = 12
        __mail_add.value = GMSystemMailAddResult.new()
        return __mail_add.value

    func get_result_case() -> int:
        return _result_case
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

enum NpcFunctionID {
    NpcFunctionID_Unspecified = 0,
    NpcFunctionID_Dialog = 1,
    NpcFunctionID_ItemShop = 2,
    NpcFunctionID_PetShop = 3,
    NpcFunctionID_PetSkillShop = 4,
    NpcFunctionID_Warehouse = 5,
    NpcFunctionID_Heal = 6,
    NpcFunctionID_Transfer = 7,
    NpcFunctionID_BattleChallenge = 8,
    NpcFunctionID_Reward = 9,
    NpcFunctionID_Exchange = 10,
    NpcFunctionID_Family = 11,
    NpcFunctionID_Fortune = 12,
    NpcFunctionID_Quiz = 13,
    NpcFunctionID_Gamble = 14,
    NpcFunctionID_Ranking = 15,
    NpcFunctionID_Auction = 16,
    NpcFunctionID_PetService = 17,
    NpcFunctionID_SavePoint = 18,
    NpcFunctionID_Quest = 19,
    NpcFunctionID_LegacyUnverified = 20,
    NpcFunctionID_Max = 21
}

class NpcNoInput:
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

class NpcShopPurchaseInput:
    extends RefCounted
    func _init():
        var service

        __product_id = PBField.new("product_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __product_id
        data[__product_id.tag] = service

        __quantity = PBField.new("quantity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __quantity
        data[__quantity.tag] = service

    var data = {}

    var __product_id: PBField
    func has_product_id() -> bool:
        if __product_id.value != null:
            return true
        return false
    func get_product_id() -> int:
        return __product_id.value
    func clear_product_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __product_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_product_id(value : int) -> void:
        __product_id.value = value

    var __quantity: PBField
    func has_quantity() -> bool:
        if __quantity.value != null:
            return true
        return false
    func get_quantity() -> int:
        return __quantity.value
    func clear_quantity() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __quantity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_quantity(value : int) -> void:
        __quantity.value = value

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

enum NpcBattleChallengeOperation {
    NpcBattleChallengeOperation_Unspecified = 0,
    NpcBattleChallengeOperation_Start = 1,
    NpcBattleChallengeOperation_Continue = 2,
    NpcBattleChallengeOperation_Abandon = 3
}

class NpcBattleChallengeInput:
    extends RefCounted
    func _init():
        var service

        __operation = PBField.new("operation", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __operation
        data[__operation.tag] = service

    var data = {}

    var __operation: PBField
    func has_operation() -> bool:
        if __operation.value != null:
            return true
        return false
    func get_operation():
        return __operation.value
    func clear_operation() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __operation.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_operation(value) -> void:
        __operation.value = value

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

class NpcExchangeInput:
    extends RefCounted
    func _init():
        var service

        __recipe_id = PBField.new("recipe_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __recipe_id
        data[__recipe_id.tag] = service

        __quantity = PBField.new("quantity", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __quantity
        data[__quantity.tag] = service

    var data = {}

    var __recipe_id: PBField
    func has_recipe_id() -> bool:
        if __recipe_id.value != null:
            return true
        return false
    func get_recipe_id() -> int:
        return __recipe_id.value
    func clear_recipe_id() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __recipe_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_recipe_id(value : int) -> void:
        __recipe_id.value = value

    var __quantity: PBField
    func has_quantity() -> bool:
        if __quantity.value != null:
            return true
        return false
    func get_quantity() -> int:
        return __quantity.value
    func clear_quantity() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __quantity.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_quantity(value : int) -> void:
        __quantity.value = value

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

class NpcInteractionReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __npc_entity_id = PBField.new("npc_entity_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __npc_entity_id
        data[__npc_entity_id.tag] = service

        __option_id = PBField.new("option_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __option_id
        data[__option_id.tag] = service

        __no_input = PBField.new("no_input", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __no_input
        service.func_ref = Callable(self, "new_no_input")
        data[__no_input.tag] = service

        __shop_purchase = PBField.new("shop_purchase", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __shop_purchase
        service.func_ref = Callable(self, "new_shop_purchase")
        data[__shop_purchase.tag] = service

        __battle_challenge = PBField.new("battle_challenge", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __battle_challenge
        service.func_ref = Callable(self, "new_battle_challenge")
        data[__battle_challenge.tag] = service

        __exchange = PBField.new("exchange", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __exchange
        service.func_ref = Callable(self, "new_exchange")
        data[__exchange.tag] = service

    var data = {}

    enum InputCase {
        INPUT_NOT_SET = 0,
        NO_INPUT = 10,
        SHOP_PURCHASE = 11,
        BATTLE_CHALLENGE = 12,
        EXCHANGE = 13,
    }
    var _input_case: int = 0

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

    var __npc_entity_id: PBField
    func has_npc_entity_id() -> bool:
        if __npc_entity_id.value != null:
            return true
        return false
    func get_npc_entity_id() -> int:
        return __npc_entity_id.value
    func clear_npc_entity_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __npc_entity_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_npc_entity_id(value : int) -> void:
        __npc_entity_id.value = value

    var __option_id: PBField
    func has_option_id() -> bool:
        if __option_id.value != null:
            return true
        return false
    func get_option_id() -> int:
        return __option_id.value
    func clear_option_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __option_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_option_id(value : int) -> void:
        __option_id.value = value

    var __no_input: PBField
    func has_no_input() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_no_input() -> NpcNoInput:
        return __no_input.value
    func clear_no_input() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __no_input.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_no_input() -> NpcNoInput:
        data[10].state = PB_SERVICE_STATE.FILLED
        _input_case = 10
        __shop_purchase.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __battle_challenge.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __exchange.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __no_input.value = NpcNoInput.new()
        return __no_input.value

    var __shop_purchase: PBField
    func has_shop_purchase() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_shop_purchase() -> NpcShopPurchaseInput:
        return __shop_purchase.value
    func clear_shop_purchase() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __shop_purchase.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_shop_purchase() -> NpcShopPurchaseInput:
        __no_input.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _input_case = 11
        __battle_challenge.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __exchange.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __shop_purchase.value = NpcShopPurchaseInput.new()
        return __shop_purchase.value

    var __battle_challenge: PBField
    func has_battle_challenge() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_battle_challenge() -> NpcBattleChallengeInput:
        return __battle_challenge.value
    func clear_battle_challenge() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __battle_challenge.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_battle_challenge() -> NpcBattleChallengeInput:
        __no_input.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __shop_purchase.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _input_case = 12
        __exchange.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __battle_challenge.value = NpcBattleChallengeInput.new()
        return __battle_challenge.value

    var __exchange: PBField
    func has_exchange() -> bool:
        return data[13].state == PB_SERVICE_STATE.FILLED
    func get_exchange() -> NpcExchangeInput:
        return __exchange.value
    func clear_exchange() -> void:
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __exchange.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_exchange() -> NpcExchangeInput:
        __no_input.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __shop_purchase.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __battle_challenge.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        data[13].state = PB_SERVICE_STATE.FILLED
        _input_case = 13
        __exchange.value = NpcExchangeInput.new()
        return __exchange.value

    func get_input_case() -> int:
        return _input_case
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

class NpcInteractionRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __npc_entity_id = PBField.new("npc_entity_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 2, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __npc_entity_id
        data[__npc_entity_id.tag] = service

        __option_id = PBField.new("option_id", PB_DATA_TYPE.UINT32, PB_RULE.OPTIONAL, 3, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32])
        service = PBServiceField.new()
        service.field = __option_id
        data[__option_id.tag] = service

        __function_id = PBField.new("function_id", PB_DATA_TYPE.ENUM, PB_RULE.OPTIONAL, 4, true, DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM])
        service = PBServiceField.new()
        service.field = __function_id
        data[__function_id.tag] = service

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

    var __npc_entity_id: PBField
    func has_npc_entity_id() -> bool:
        if __npc_entity_id.value != null:
            return true
        return false
    func get_npc_entity_id() -> int:
        return __npc_entity_id.value
    func clear_npc_entity_id() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __npc_entity_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_npc_entity_id(value : int) -> void:
        __npc_entity_id.value = value

    var __option_id: PBField
    func has_option_id() -> bool:
        if __option_id.value != null:
            return true
        return false
    func get_option_id() -> int:
        return __option_id.value
    func clear_option_id() -> void:
        data[3].state = PB_SERVICE_STATE.UNFILLED
        __option_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.UINT32]
    func set_option_id(value : int) -> void:
        __option_id.value = value

    var __function_id: PBField
    func has_function_id() -> bool:
        if __function_id.value != null:
            return true
        return false
    func get_function_id():
        return __function_id.value
    func clear_function_id() -> void:
        data[4].state = PB_SERVICE_STATE.UNFILLED
        __function_id.value = DEFAULT_VALUES_3[PB_DATA_TYPE.ENUM]
    func set_function_id(value) -> void:
        __function_id.value = value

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

class CharacterTeamJoinReq:
    extends RefCounted
    func _init():
        var service

        __target = PBField.new("target", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __target
        service.func_ref = Callable(self, "new_target")
        data[__target.tag] = service

    var data = {}

    var __target: PBField
    func has_target() -> bool:
        if __target.value != null:
            return true
        return false
    func get_target() -> CharacterKey:
        return __target.value
    func clear_target() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_target() -> CharacterKey:
        __target.value = CharacterKey.new()
        return __target.value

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

class CharacterTeamJoinRes:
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

class CharacterTeamLeaveReq:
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

class CharacterTeamLeaveRes:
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

class CharacterTeamDisbandReq:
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

class CharacterTeamDisbandRes:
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

class CharacterTeamKickReq:
    extends RefCounted
    func _init():
        var service

        __target = PBField.new("target", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __target
        service.func_ref = Callable(self, "new_target")
        data[__target.tag] = service

    var data = {}

    var __target: PBField
    func has_target() -> bool:
        if __target.value != null:
            return true
        return false
    func get_target() -> CharacterKey:
        return __target.value
    func clear_target() -> void:
        data[1].state = PB_SERVICE_STATE.UNFILLED
        __target.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_target() -> CharacterKey:
        __target.value = CharacterKey.new()
        return __target.value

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

class CharacterTeamKickRes:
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

class CharacterTeamOperationReq:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __join = PBField.new("join", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __join
        service.func_ref = Callable(self, "new_join")
        data[__join.tag] = service

        __leave = PBField.new("leave", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __leave
        service.func_ref = Callable(self, "new_leave")
        data[__leave.tag] = service

        __disband = PBField.new("disband", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __disband
        service.func_ref = Callable(self, "new_disband")
        data[__disband.tag] = service

        __kick = PBField.new("kick", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __kick
        service.func_ref = Callable(self, "new_kick")
        data[__kick.tag] = service

    var data = {}

    enum OperationCase {
        OPERATION_NOT_SET = 0,
        JOIN = 10,
        LEAVE = 11,
        DISBAND = 12,
        KICK = 13,
    }
    var _operation_case: int = 0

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

    var __join: PBField
    func has_join() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_join() -> CharacterTeamJoinReq:
        return __join.value
    func clear_join() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_join() -> CharacterTeamJoinReq:
        data[10].state = PB_SERVICE_STATE.FILLED
        _operation_case = 10
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __join.value = CharacterTeamJoinReq.new()
        return __join.value

    var __leave: PBField
    func has_leave() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_leave() -> CharacterTeamLeaveReq:
        return __leave.value
    func clear_leave() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_leave() -> CharacterTeamLeaveReq:
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _operation_case = 11
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = CharacterTeamLeaveReq.new()
        return __leave.value

    var __disband: PBField
    func has_disband() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_disband() -> CharacterTeamDisbandReq:
        return __disband.value
    func clear_disband() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_disband() -> CharacterTeamDisbandReq:
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _operation_case = 12
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = CharacterTeamDisbandReq.new()
        return __disband.value

    var __kick: PBField
    func has_kick() -> bool:
        return data[13].state == PB_SERVICE_STATE.FILLED
    func get_kick() -> CharacterTeamKickReq:
        return __kick.value
    func clear_kick() -> void:
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_kick() -> CharacterTeamKickReq:
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        data[13].state = PB_SERVICE_STATE.FILLED
        _operation_case = 13
        __kick.value = CharacterTeamKickReq.new()
        return __kick.value

    func get_operation_case() -> int:
        return _operation_case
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

class CharacterTeamOperationRes:
    extends RefCounted
    func _init():
        var service

        __character_uuid = PBField.new("character_uuid", PB_DATA_TYPE.UINT64, PB_RULE.OPTIONAL, 1, true, DEFAULT_VALUES_3[PB_DATA_TYPE.UINT64])
        service = PBServiceField.new()
        service.field = __character_uuid
        data[__character_uuid.tag] = service

        __join = PBField.new("join", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 10, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __join
        service.func_ref = Callable(self, "new_join")
        data[__join.tag] = service

        __leave = PBField.new("leave", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 11, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __leave
        service.func_ref = Callable(self, "new_leave")
        data[__leave.tag] = service

        __disband = PBField.new("disband", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 12, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __disband
        service.func_ref = Callable(self, "new_disband")
        data[__disband.tag] = service

        __kick = PBField.new("kick", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 13, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __kick
        service.func_ref = Callable(self, "new_kick")
        data[__kick.tag] = service

    var data = {}

    enum OperationCase {
        OPERATION_NOT_SET = 0,
        JOIN = 10,
        LEAVE = 11,
        DISBAND = 12,
        KICK = 13,
    }
    var _operation_case: int = 0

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

    var __join: PBField
    func has_join() -> bool:
        return data[10].state == PB_SERVICE_STATE.FILLED
    func get_join() -> CharacterTeamJoinRes:
        return __join.value
    func clear_join() -> void:
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_join() -> CharacterTeamJoinRes:
        data[10].state = PB_SERVICE_STATE.FILLED
        _operation_case = 10
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __join.value = CharacterTeamJoinRes.new()
        return __join.value

    var __leave: PBField
    func has_leave() -> bool:
        return data[11].state == PB_SERVICE_STATE.FILLED
    func get_leave() -> CharacterTeamLeaveRes:
        return __leave.value
    func clear_leave() -> void:
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_leave() -> CharacterTeamLeaveRes:
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        data[11].state = PB_SERVICE_STATE.FILLED
        _operation_case = 11
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = CharacterTeamLeaveRes.new()
        return __leave.value

    var __disband: PBField
    func has_disband() -> bool:
        return data[12].state == PB_SERVICE_STATE.FILLED
    func get_disband() -> CharacterTeamDisbandRes:
        return __disband.value
    func clear_disband() -> void:
        data[12].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_disband() -> CharacterTeamDisbandRes:
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        data[12].state = PB_SERVICE_STATE.FILLED
        _operation_case = 12
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = CharacterTeamDisbandRes.new()
        return __disband.value

    var __kick: PBField
    func has_kick() -> bool:
        return data[13].state == PB_SERVICE_STATE.FILLED
    func get_kick() -> CharacterTeamKickRes:
        return __kick.value
    func clear_kick() -> void:
        data[13].state = PB_SERVICE_STATE.UNFILLED
        __kick.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_kick() -> CharacterTeamKickRes:
        __join.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[10].state = PB_SERVICE_STATE.UNFILLED
        __leave.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[11].state = PB_SERVICE_STATE.UNFILLED
        __disband.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
        data[12].state = PB_SERVICE_STATE.UNFILLED
        data[13].state = PB_SERVICE_STATE.FILLED
        _operation_case = 13
        __kick.value = CharacterTeamKickRes.new()
        return __kick.value

    func get_operation_case() -> int:
        return _operation_case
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

enum MsgID {
    MsgIDUnknown_CMD = 0,
    AccountVerifyReq_CMD = 1,
    AccountVerifyRes_CMD = 2,
    AccountOfflineReq_CMD = 3,
    AccountHeartbeatReq_CMD = 17,
    AccountHeartbeatRes_CMD = 18,
    AccountRecordReq_CMD = 19,
    AccountRecordRes_CMD = 20,
    AccountRobotPingReq_CMD = 23,
    AccountRobotPingRes_CMD = 24,
    CharacterCreateReq_CMD = 4096,
    CharacterCreateRes_CMD = 4097,
    CharacterOnlineReq_CMD = 4098,
    CharacterOnlineRes_CMD = 4099,
    CharacterOfflineReq_CMD = 4100,
    CharacterOfflineRes_CMD = 4101,
    CharacterNotify_CMD = 4113,
    CharacterSettingSetReq_CMD = 4105,
    CharacterSettingSetRes_CMD = 4106,
    CharacterAttributeAddReq_CMD = 4107,
    CharacterAttributeAddRes_CMD = 4108,
    CharacterAttributeResetReq_CMD = 4109,
    CharacterAttributeResetRes_CMD = 4110,
    CombatAutoEncounterSetReq_CMD = 1048577,
    CombatAutoEncounterSetRes_CMD = 1048578,
    CombatBattleStartNotify_CMD = 1048580,
    CombatRoundActionReq_CMD = 1048581,
    CombatRoundActionRes_CMD = 1048582,
    CombatRoundResultNotify_CMD = 1048584,
    CombatFlowCompleteReq_CMD = 1048585,
    CombatFlowCompleteRes_CMD = 1048586,
    CharacterEquipmentReplaceReq_CMD = 4111,
    CharacterEquipmentReplaceRes_CMD = 4112,
    GMCommandReq_CMD = 61440,
    GMCommandRes_CMD = 61441,
    ItemUseReq_CMD = 12288,
    ItemUseRes_CMD = 12289,
    ItemWarehouseDepositReq_CMD = 12291,
    ItemWarehouseDepositRes_CMD = 12292,
    ItemWarehouseWithdrawReq_CMD = 12293,
    ItemWarehouseWithdrawRes_CMD = 12294,
    ShopPurchaseReq_CMD = 12295,
    ShopPurchaseRes_CMD = 12296,
    ItemSynthesisReq_CMD = 12297,
    ItemSynthesisRes_CMD = 12298,
    EquipmentSkillAttachReq_CMD = 12299,
    EquipmentSkillAttachRes_CMD = 12300,
    EquipmentElementAttachReq_CMD = 12301,
    EquipmentElementAttachRes_CMD = 12302,
    CharacterMailboxGetReq_CMD = 20480,
    CharacterMailboxGetRes_CMD = 20481,
    CharacterMailReadReq_CMD = 20482,
    CharacterMailReadRes_CMD = 20483,
    CharacterMailDeleteReq_CMD = 20484,
    CharacterMailDeleteRes_CMD = 20485,
    CharacterMapEnterReq_CMD = 4124,
    CharacterMapEnterRes_CMD = 4125,
    MovePathReq_CMD = 4127,
    MovePathRes_CMD = 4128,
    EntityMoveNotify_CMD = 4129,
    MoveSyncNotify_CMD = 4130,
    EntityStopNotify_CMD = 4131,
    TeleportNotify_CMD = 4132,
    CharacterMapEventNotify_CMD = 4126,
    NpcInteractionReq_CMD = 24576,
    NpcInteractionRes_CMD = 24577,
    PetCarryStatusSetReq_CMD = 8192,
    PetCarryStatusSetRes_CMD = 8193,
    PetWarehouseDepositReq_CMD = 8195,
    PetWarehouseDepositRes_CMD = 8196,
    PetWarehouseWithdrawReq_CMD = 8197,
    PetWarehouseWithdrawRes_CMD = 8198,
    PetNickSetReq_CMD = 8199,
    PetNickSetRes_CMD = 8200,
    PetSkillSetReq_CMD = 8201,
    PetSkillSetRes_CMD = 8202,
    TaskAcceptReq_CMD = 28672,
    TaskAcceptRes_CMD = 28673,
    TaskSubmitReq_CMD = 28674,
    TaskSubmitRes_CMD = 28675,
    TaskStepRewardClaimReq_CMD = 28676,
    TaskStepRewardClaimRes_CMD = 28677,
    CharacterTaskChangedNotify_CMD = 28678,
    TaskBattleChallengeReq_CMD = 28679,
    TaskBattleChallengeRes_CMD = 28680,
    CharacterTeamOperationReq_CMD = 4121,
    CharacterTeamOperationRes_CMD = 4122
}

enum AccountRecordLimit {
    AccountRecordLimit_Unspecified = 0,
    AccountRecordLimit_MaxCharacterSlotCount = 5,
    AccountRecordLimit_MaxPetWarehouseCount = 100,
    AccountRecordLimit_MaxItemWarehouseCount = 200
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

        __item_warehouse = PBField.new("item_warehouse", PB_DATA_TYPE.MESSAGE, PB_RULE.OPTIONAL, 31, true, DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE])
        service = PBServiceField.new()
        service.field = __item_warehouse
        service.func_ref = Callable(self, "new_item_warehouse")
        data[__item_warehouse.tag] = service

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

    var __item_warehouse: PBField
    func has_item_warehouse() -> bool:
        if __item_warehouse.value != null:
            return true
        return false
    func get_item_warehouse() -> ItemContainerRecord:
        return __item_warehouse.value
    func clear_item_warehouse() -> void:
        data[31].state = PB_SERVICE_STATE.UNFILLED
        __item_warehouse.value = DEFAULT_VALUES_3[PB_DATA_TYPE.MESSAGE]
    func new_item_warehouse() -> ItemContainerRecord:
        __item_warehouse.value = ItemContainerRecord.new()
        return __item_warehouse.value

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

        var __character_effective_attribute_list_default: Array[CharacterEffectiveAttribute] = []
        __character_effective_attribute_list = PBField.new("character_effective_attribute_list", PB_DATA_TYPE.MESSAGE, PB_RULE.REPEATED, 2, true, __character_effective_attribute_list_default)
        service = PBServiceField.new()
        service.field = __character_effective_attribute_list
        service.func_ref = Callable(self, "add_character_effective_attribute_list")
        data[__character_effective_attribute_list.tag] = service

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

    var __character_effective_attribute_list: PBField
    func get_character_effective_attribute_list() -> Array[CharacterEffectiveAttribute]:
        return __character_effective_attribute_list.value
    func clear_character_effective_attribute_list() -> void:
        data[2].state = PB_SERVICE_STATE.UNFILLED
        __character_effective_attribute_list.value.clear()
    func add_character_effective_attribute_list() -> CharacterEffectiveAttribute:
        var element = CharacterEffectiveAttribute.new()
        __character_effective_attribute_list.value.append(element)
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

class AccountRobotPingReq:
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

class AccountRobotPingRes:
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

################ USER DATA END #################

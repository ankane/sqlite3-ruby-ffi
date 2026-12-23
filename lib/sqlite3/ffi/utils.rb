module SQLite3
  module FFI
    Context =
      Struct.new(
        :db,
        :busy_handler,
        :functions,
        :collations,
        :aggregators,
        :trace_handler,
        :authorizer,
        :stmt_timeout,
        :stmt_deadline,
        :owner,
        :readonly,
        :discarded,
        :deserializing,
        :backups,
        :refs
      ) do
        def initialize(*)
          super
          self.deserializing ||= 0
        end
      end

    def self.sqlite3val2rb(val)
      case CApi.sqlite3_value_type(val)
      when CApi::SQLITE_INTEGER
        CApi.sqlite3_value_int64(val)
      when CApi::SQLITE_FLOAT
        CApi.sqlite3_value_double(val)
      when CApi::SQLITE_TEXT
        len = CApi.sqlite3_value_bytes(val)
        CApi.sqlite3_value_text(val).read_bytes(len).force_encoding(Encoding::UTF_8).freeze
      when CApi::SQLITE_BLOB
        len = CApi.sqlite3_value_bytes(val)
        CApi.sqlite3_value_text(val).read_bytes(len).freeze
      when CApi::SQLITE_NULL
        nil
      else
        raise RuntimeError, "bad type"
      end
    end

    def self.set_sqlite3_func_result(ctx, result)
      case result
      when NilClass
        CApi.sqlite3_result_null(ctx)
      when Integer
        CApi.sqlite3_result_int64(ctx, result)
      when Float
        CApi.sqlite3_result_double(ctx, result)
      when String
        if result.is_a?(Blob) || result.encoding == Encoding::BINARY
          CApi.sqlite3_result_blob(ctx, result, rstring_lenint(result), CApi::SQLITE_TRANSIENT)
        else
          CApi.sqlite3_result_text(ctx, result, rstring_lenint(result), CApi::SQLITE_TRANSIENT)
        end
      else
        raise RuntimeError, "can't return #{result.class.name}"
      end
    end

    def self.interned_utf8_cstr(str)
      -str.force_encoding(Encoding::UTF_8)
    end

    def self.interned_downcased_utf8_cstr(str)
      -str.force_encoding(Encoding::UTF_8).downcase(:ascii)
    end

    def self.string_value(obj)
      unless obj.respond_to?(:to_str)
        val =
          case obj
          when nil
            "nil"
          when true, false
            obj.to_s
          else
            obj.class.name
          end
        raise TypeError, "no implicit conversion of #{val} into String"
      end
      obj.to_str
    end

    def self.string_value_cstr(obj)
      obj = string_value(obj)
      if obj.include?("\x00")
        raise ArgumentError, "string contains null byte"
      end
      obj
    end

    INT_MAX = 2**31 - 1

    INT64_MIN = -(2**63)
    INT64_MAX = 2**63 - 1

    def self.rstring_lenint(obj)
      n = obj.bytesize
      if n > INT_MAX
        raise RangeError, "integer %p too big to convert to int" % [n]
      end
      n
    end

    OBJECT_REGISTRY = ObjectSpace::WeakMap.new

    def self.wrap(obj)
      OBJECT_REGISTRY[obj.object_id] = obj
      ::FFI::Pointer.new(obj.object_id)
    end

    def self.unwrap(ptr)
      OBJECT_REGISTRY[ptr.to_i] || (raise "object not found")
    end
  end
end

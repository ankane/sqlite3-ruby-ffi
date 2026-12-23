module SQLite3
  class Backup
    def initialize(dstdb, dstname, srcdb, srcname)
      dstname = FFI.string_value(dstname)
      srcname = FFI.string_value(srcname)

      if @p
        raise SQLite3::Exception, "backup is already initialized"
      end
      ddb_ctx = dstdb.instance_variable_get(:@ctx)
      sdb_ctx = srcdb.instance_variable_get(:@ctx)

      if !sdb_ctx.db
        raise ArgumentError, "cannot backup from a closed database"
      end
      if !ddb_ctx.db
        raise ArgumentError, "cannot backup to a closed database"
      end
      if ddb_ctx.deserializing != 0
        raise SQLite3::BusyException, "cannot backup to a connection during deserialize"
      end

      p_backup =
        FFI::CApi.sqlite3_backup_init(
          ddb_ctx.db,
          dstname,
          sdb_ctx.db,
          srcname
        )

      if !p_backup.null?
        @p = p_backup
        @dst = dstdb
        @src = srcdb
        @dst_ctx = ddb_ctx
        @next = ddb_ctx.backups
        ddb_ctx.backups = self
        # TODO fix
        (sdb_ctx.refs ||= []) << self
      else
        FFI.check(ddb_ctx.db, FFI::CApi.sqlite3_errcode(ddb_ctx.db))
      end
    end

    def step(n_page)
      pages = n_page.to_int

      require_open_backup
      require_idle_backup

      frame = FFI::CallbackFrame.new
      FFI.push_callback_frame(frame)
      @in_step = true
      status = FFI::CApi.sqlite3_backup_step(@p, pages)
      @in_step = false
      if (callback_state = FFI.pop_callback_frame(frame))
        raise callback_state
      end
      status
    end

    def finish
      require_open_backup
      require_idle_backup
      backup_finish
      @dst = nil
      @src = nil
      nil
    end

    def remaining
      require_open_backup

      FFI::CApi.sqlite3_backup_remaining(@p)
    end

    def pagecount
      require_open_backup

      FFI::CApi.sqlite3_backup_pagecount(@p)
    end

    private

    def require_open_backup
      if @p.nil? || @p.null?
        raise SQLite3::Exception, "cannot use a closed backup"
      end
    end

    def require_idle_backup
      if @in_step
        raise SQLite3::Exception, "cannot use a backup while it is running a step"
      end
    end

    def backup_unlink
      pp = @dst_ctx.backups
      ref = nil
      while !pp.nil?
        if pp == self
          if ref
            ref.instance_variable_set(:@next, @next)
          else
            @dst_ctx.backups = @next
          end
          break
        end
        ref = pp
        pp = pp.instance_variable_get(:@next)
      end
      @dst_ctx = nil
      @next = nil
      # TODO fix
      @src.instance_variable_get(:@ctx).refs.delete(self)
    end

    def backup_finish
      backup_unlink
      FFI::CApi.sqlite3_backup_finish(@p)
      @p = nil
    end

    def backup_free
      if @p
        backup_finish
      end
    end
  end
end

module SQLite3::FFI::TestCase
  def before_setup
    skip_tests = []

    # not needed when stress testing
    if stress? || i_am_running_in_valgrind
      skip_tests << "IntegrationAggregateTestCase#test_multi_argument_step_arguments_survive_gc"
      skip_tests << "SQLite3::TestStatement#test_step_with_a_row_of_many_columns"
    end
    skip_tests << "SQLite3::TestDatabase#test_function_gc_segfault" if stress?

    # can use JRUBY_OPTS=-X+O to enable ObjectSpace.each_object, but behavior differs
    if RUBY_ENGINE == "jruby"
      skip_tests << "IntegrationAggregateTestCase#test_aggregate_instances_are_released_after_each_query"
      skip_tests << "IntegrationAggregateTestCase#test_aggregate_instance_is_released_after_a_query_over_no_rows"
      skip_tests << "IntegrationAggregateTestCase#test_aggregate_instance_is_released_after_an_exception_in_step"
      skip_tests << "IntegrationAggregateTestCase#test_aggregate_instance_is_released_after_an_interrupt"
      skip_tests << "SQLite3::TestCollation#test_replacing_a_collation_releases_the_previous_comparator"
      skip_tests << "SQLite3::TestCollation#test_replacing_a_collation_by_another_case_releases_the_previous_comparator"
    end

    # https://github.com/jruby/jruby/issues/9892
    if RUBY_ENGINE == "jruby"
      skip_tests << "IntegrationAggregateTestCase#test_aggregate_throw_unwinds_to_its_catch"
    end

    if RUBY_ENGINE == "ruby"
      skip_tests << "SQLite3::TestSQLite3#test_non_main_ractor_cannot_open_a_database_unless_ractor_safe"
    end

    # specific to C extension
    skip_tests << "SQLite3::TestDatabase#test_typed_data_struct_name"
    skip_tests << "SQLite3::TestStatement#test_bind_text_does_not_allocate"
    skip_tests << "SQLite3::TestStatement#test_step_does_not_allocate_when_done"
    skip_tests << "SQLite3::TestStatement#test_step_does_not_allocate_when_done"
    skip_tests << "SQLite3::TestStatement#test_typed_data_struct_name"

    # fail due to timing
    if stress?
      skip_tests << "IntegrationStatementTestCase#test_long_running_statements_get_interrupted_when_statement_timeout_set"
      skip_tests << "IntegrationStatementTestCase#test_statements_that_finish_within_statement_timeout_are_not_interrupted"
    end

    # slow
    if i_am_running_in_valgrind
      skip_tests << "IntegrationStatementTestCase#test_statement_timeout_of_zero_disables_the_timeout"
      skip_tests << "SQLite3::TestResultSet#test_to_a_as_hash_can_be_interrupted"
      skip_tests << "SQLite3::TestResultSet#test_to_a_can_be_interrupted"
    elsif stress?
      skip_tests << "IntegrationStatementTestCase#test_statement_timeout_applies_to_each_preparation_of_a_statement"
      skip_tests << "SQLite3::TestDatabase#test_execute_batch2_when_a_callback_mutates_the_sql_string"
    end

    skip if skip_tests.include?("#{self.class.name}##{name}")

    super
  end

  def stress?
    gc_level == :stress
  end
end

SQLite3::TestCase.prepend(SQLite3::FFI::TestCase)

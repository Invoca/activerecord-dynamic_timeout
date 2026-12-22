# frozen_string_literal: true

require "active_record/dynamic_timeout/initializer"
require "sqlite3"

RSpec.describe "Sqlite3 Integration Tests", sqlite: true, skip: SQLite3::VERSION < "2" ? "SQLite3 version #{SQLite3::VERSION} not supported" : nil do
  let(:slow_query) do
    "WITH RECURSIVE r(i) AS (VALUES(1) UNION ALL SELECT i + 1 FROM r WHERE i < 1000000) SELECT count(*) FROM r"
  end

  before(:all) do
    configure_database(File.expand_path("../fixtures/sqlite_db_config.yml", __dir__))
    ActiveRecord::DynamicTimeout::Initializer.initialize!
  end

  before do
    create_test_model_table
  end

  it "sets the lock timeout on the connection" do
    expect do
      ActiveRecord::Base.with_timeout(0.001.seconds) do
        ActiveRecord::Base.connection.execute(slow_query)
      end
    end.to raise_error(ActiveRecord::StatementInvalid, /interrupted/)
  end

  it "properly resets the statement timeout when the connection is checked in" do
    connection = ActiveRecord::Base.connection
    ActiveRecord::Base.with_timeout(1.seconds) do
      connection.execute("SELECT 1")
      connection.close
    end
    TestModel.all.to_a
  end

  it "properly resets the statment timeout after an error" do
    expect do
      ActiveRecord::Base.with_timeout(0.001.seconds) do
        ActiveRecord::Base.connection.execute(slow_query)
      end
    end.to raise_error(ActiveRecord::StatementInvalid, /interrupted/)
    expect do
      ActiveRecord::Base.connection.execute(slow_query)
    end.to_not raise_error
  end
end

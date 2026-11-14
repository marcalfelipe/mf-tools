# Dentaku v4.1.0 (MIT, ver ../LICENSE), embutido no MF Janela Paramétrica.
# Único ajuste em relação ao original: sem concurrent-ruby (não vem no
# SketchUp) — o atalho global usa uma calculadora simples em vez de uma por
# thread, e as funções globais Dentaku()/Dentaku!() foram removidas pra não
# poluir o Object do SketchUp. O resto da lib está intocado.
require "bigdecimal"
require "dentaku/calculator"
require "dentaku/version"

module Dentaku
  @enable_ast_caching = false
  @enable_dependency_order_caching = false
  @enable_identifier_caching = false
  @aliases = {}

  def self.evaluate(expression, data = {}, &block)
    calculator.value.evaluate(expression, data, &block)
  end

  def self.evaluate!(expression, data = {}, &block)
    calculator.value.evaluate!(expression, data, &block)
  end

  def self.enable_caching!
    enable_ast_cache!
    enable_dependency_order_cache!
    enable_identifier_cache!
  end

  def self.enable_ast_cache!
    @enable_ast_caching = true
  end

  def self.cache_ast?
    @enable_ast_caching
  end

  def self.enable_dependency_order_cache!
    @enable_dependency_order_caching = true
  end

  def self.cache_dependency_order?
    @enable_dependency_order_caching
  end

  def self.enable_identifier_cache!
    @enable_identifier_caching = true
  end

  def self.cache_identifier?
    @enable_identifier_caching
  end

  def self.aliases
    @aliases
  end

  def self.aliases=(hash)
    @aliases = hash
  end

  def self.calculator
    @calculator ||= Struct.new(:value).new(Dentaku::Calculator.new)
  end
end

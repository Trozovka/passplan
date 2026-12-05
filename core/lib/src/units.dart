/// Unit conversions for cargo work. Exact definitions (SI / international
/// agreements); no rounding until display.
library;

class Unit {
  final String name, symbol;
  final double toBase; // multiply a value in this unit to get the base unit
  final double offset; // for temperature only: base = value * toBase + offset
  const Unit(this.name, this.symbol, this.toBase, [this.offset = 0]);
}

class UnitGroup {
  final String name;
  final List<Unit> units; // first unit is the base
  const UnitGroup(this.name, this.units);

  double convert(double v, Unit from, Unit to) => ((v * from.toBase + from.offset) - to.offset) / to.toBase;
}

const _lt = 1.0160469088; // long ton in tonnes (2240 lb)
const _st = 0.90718474; // short ton in tonnes (2000 lb)
const _ft3 = 0.028316846592; // cubic foot in m3

const unitGroups = [
  UnitGroup('Weight', [
    Unit('Metric tons', 'mt', 1),
    Unit('Long tons', 'LT', _lt),
    Unit('Short tons', 'ST', _st),
    Unit('Kilograms', 'kg', 0.001),
    Unit('Pounds', 'lb', 0.00045359237),
  ]),
  UnitGroup('Length', [
    Unit('Metres', 'm', 1),
    Unit('Feet', 'ft', 0.3048),
    Unit('Inches', 'in', 0.0254),
    Unit('Centimetres', 'cm', 0.01),
    Unit('Nautical miles', 'NM', 1852),
  ]),
  UnitGroup('Volume', [
    Unit('Cubic metres', 'm3', 1),
    Unit('Cubic feet', 'ft3', _ft3),
    Unit('Barrels (US oil)', 'bbl', 0.158987294928),
    Unit('US gallons', 'US gal', 0.003785411784),
    Unit('Litres', 'L', 0.001),
  ]),
  UnitGroup('Stowage factor', [
    Unit('Cubic metres per metric ton', 'm3/mt', 1),
    Unit('Cubic feet per long ton', 'ft3/LT', _ft3 / _lt),
    Unit('Cubic feet per metric ton', 'ft3/mt', _ft3),
  ]),
  UnitGroup('Density', [
    Unit('Tonnes per cubic metre', 't/m3', 1),
    Unit('Kilograms per cubic metre', 'kg/m3', 0.001),
    Unit('Pounds per cubic foot', 'lb/ft3', 0.00045359237 / _ft3),
  ]),
  UnitGroup('Speed', [
    Unit('Knots', 'kn', 1),
    Unit('Metres per second', 'm/s', 3600 / 1852),
    Unit('Kilometres per hour', 'km/h', 1000 / 1852),
  ]),
  UnitGroup('Temperature', [
    Unit('Celsius', '°C', 1),
    Unit('Fahrenheit', '°F', 5 / 9, -32 * 5 / 9),
    Unit('Kelvin', 'K', 1, -273.15),
  ]),
];

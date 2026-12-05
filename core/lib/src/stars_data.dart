// GENERATED from the HYG database v4.1 (Hipparcos positions, ICRS J2000.0),
// the 57 Nautical Almanac navigational stars and Polaris.
// [number, name, RA hours, Dec degrees, pmRA* mas/yr, pmDec mas/yr, magnitude]
// ignore_for_file: lines_longer_than_80_chars

class StarData {
  final int number; final String name; final double raHours, decDeg, pmRa, pmDec, mag;
  const StarData(this.number, this.name, this.raHours, this.decDeg, this.pmRa, this.pmDec, this.mag);
}

const navStars = <StarData>[
  StarData(1, 'Alpheratz', 0.139791, 29.090432, 135.68, -162.95, 2.07), // HIP 677
  StarData(2, 'Ankaa', 0.438056, -42.305981, 232.76, -353.64, 2.4), // HIP 2081
  StarData(3, 'Schedar', 0.675116, 56.537331, 50.36, -32.17, 2.24), // HIP 3179
  StarData(4, 'Diphda', 0.72649, -17.986605, 232.79, 32.71, 2.04), // HIP 3419
  StarData(5, 'Achernar', 1.628556, -57.236757, 88.02, -40.08, 0.45), // HIP 7588
  StarData(6, 'Hamal', 2.119555, 23.462423, 190.73, -145.77, 2.01), // HIP 9884
  StarData(7, 'Acamar', 2.971023, -40.304672, -53.53, 25.71, 2.88), // HIP 13847
  StarData(8, 'Menkar', 3.037992, 4.089734, -11.81, -78.76, 2.54), // HIP 14135
  StarData(9, 'Mirfak', 3.405378, 49.86118, 24.11, -26.01, 1.79), // HIP 15863
  StarData(10, 'Aldebaran', 4.598677, 16.509301, 62.78, -189.36, 0.87), // HIP 21421
  StarData(11, 'Rigel', 5.242298, -8.20164, 1.87, -0.56, 0.18), // HIP 24436
  StarData(12, 'Capella', 5.27815, 45.997991, 75.52, -427.13, 0.08), // HIP 24608
  StarData(13, 'Bellatrix', 5.418851, 6.349702, -8.75, -13.28, 1.64), // HIP 25336
  StarData(14, 'Elnath', 5.438198, 28.60745, 23.28, -174.22, 1.65), // HIP 25428
  StarData(15, 'Alnilam', 5.603559, -1.20192, 1.49, -1.06, 1.69), // HIP 26311
  StarData(16, 'Betelgeuse', 5.919529, 7.407063, 27.33, 10.86, 0.45), // HIP 27989
  StarData(17, 'Canopus', 6.399195, -52.69566, 19.99, 23.67, -0.62), // HIP 30438
  StarData(18, 'Sirius', 6.752481, -16.716116, -546.01, -1223.08, -1.44), // HIP 32349
  StarData(19, 'Adhara', 6.977097, -28.972084, 2.63, 2.29, 1.5), // HIP 33579
  StarData(20, 'Procyon', 7.655033, 5.224993, -716.57, -1034.58, 0.4), // HIP 37279
  StarData(21, 'Pollux', 7.755277, 28.026199, -625.69, -45.95, 1.16), // HIP 37826
  StarData(22, 'Avior', 8.375236, -59.509483, -25.34, 22.72, 1.86), // HIP 41037
  StarData(23, 'Suhail', 9.133268, -43.432589, -23.21, 14.28, 2.23), // HIP 44816
  StarData(24, 'Miaplacidus', 9.220041, -69.717208, -157.66, 108.91, 1.67), // HIP 45238
  StarData(25, 'Alphard', 9.45979, -8.658603, -14.49, 33.25, 1.99), // HIP 46390
  StarData(26, 'Regulus', 10.139532, 11.967207, -249.4, 4.91, 1.36), // HIP 49669
  StarData(27, 'Dubhe', 11.062155, 61.751033, -136.46, -35.25, 1.81), // HIP 54061
  StarData(28, 'Denebola', 11.817663, 14.57206, -499.02, -113.78, 2.14), // HIP 57632
  StarData(29, 'Gienah', 12.263437, -17.541929, -159.58, 22.31, 2.58), // HIP 59803
  StarData(30, 'Acrux', 12.443311, -63.099092, -35.37, -14.73, 0.77), // HIP 60718
  StarData(31, 'Gacrux', 12.519429, -57.113212, 27.94, -264.33, 1.59), // HIP 61084
  StarData(32, 'Alioth', 12.900472, 55.959821, 111.74, -8.99, 1.76), // HIP 62956
  StarData(33, 'Spica', 13.419883, -11.161322, -42.5, -31.73, 0.98), // HIP 65474
  StarData(34, 'Alkaid', 13.792354, 49.313265, -121.23, -15.56, 1.85), // HIP 67301
  StarData(35, 'Hadar', 14.063729, -60.373039, -33.96, -25.06, 0.61), // HIP 68702
  StarData(36, 'Menkent', 14.111395, -36.369954, -519.29, -517.87, 2.06), // HIP 68933
  StarData(37, 'Arcturus', 14.26103, 19.18241, -1093.45, -1999.4, -0.05), // HIP 69673
  StarData(38, 'Rigil Kentaurus', 14.660765, -60.833976, -3678.19, 481.84, -0.01), // HIP 71683
  StarData(39, 'Zubenelgenubi', 14.847977, -16.041778, -105.69, -69.0, 2.75), // HIP 72622
  StarData(40, 'Kochab', 14.845105, 74.155505, -32.29, 11.91, 2.07), // HIP 72607
  StarData(41, 'Alphecca', 15.578128, 26.714693, 120.38, -89.44, 2.22), // HIP 76267
  StarData(42, 'Antares', 16.490128, -26.432002, -10.16, -23.21, 1.06), // HIP 80763
  StarData(43, 'Atria', 16.811077, -69.027715, 17.85, -32.92, 1.91), // HIP 82273
  StarData(44, 'Sabik', 17.172968, -15.72491, 41.16, 97.65, 2.43), // HIP 84012
  StarData(45, 'Shaula', 17.560145, -37.103821, -8.9, -29.95, 1.62), // HIP 85927
  StarData(46, 'Rasalhague', 17.582241, 12.560035, 110.08, -222.61, 2.08), // HIP 86032
  StarData(47, 'Eltanin', 17.943437, 51.488895, -8.52, -23.05, 2.24), // HIP 87833
  StarData(48, 'Kaus Australis', 18.402868, -34.384616, -39.61, -124.05, 1.79), // HIP 90185
  StarData(49, 'Vega', 18.61564, 38.783692, 201.02, 287.46, 0.03), // HIP 91262
  StarData(50, 'Nunki', 18.92109, -26.296722, 13.87, -52.65, 2.05), // HIP 92855
  StarData(51, 'Altair', 19.846388, 8.868322, 536.82, 385.54, 0.76), // HIP 97649
  StarData(52, 'Peacock', 20.427459, -56.73509, 7.71, -86.15, 1.94), // HIP 100751
  StarData(53, 'Deneb', 20.690532, 45.280338, 1.56, 1.55, 1.25), // HIP 102098
  StarData(54, 'Enif', 21.736433, 9.875011, 30.02, 1.38, 2.38), // HIP 107315
  StarData(55, 'Alnair', 22.137209, -46.960975, 127.6, -147.91, 1.73), // HIP 109268
  StarData(56, 'Fomalhaut', 22.960838, -29.622236, 329.22, -164.22, 1.17), // HIP 113368
  StarData(57, 'Markab', 23.079348, 15.205264, 61.1, -42.56, 2.49), // HIP 113963
  StarData(0, 'Polaris', 2.52975, 89.264109, 44.22, -11.74, 1.97), // HIP 11767
];

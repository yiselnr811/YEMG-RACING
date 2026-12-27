using System;
using System.Collections.Generic;
using UnityEngine;

namespace TRIKE {
 [Serializable] public sealed class CubanTrack {
  public string id,name,province,landmark,biome,timeOfDay; public Color roadTint; public Vector3[] points;
  public CubanTrack(string i,string n,string p,string l,string b,string t,Color c,params Vector3[] v){id=i;name=n;province=p;landmark=l;biome=b;timeOfDay=t;roadTint=c;points=v;}
 }
 public static class CubanTrackCatalog {
  // Original fictional racing layouts inspired by real landmarks, not surveyed road alignments.
  public static readonly List<CubanTrack> All=new List<CubanTrack>{
   new CubanTrack("habana_malecon","Malecón y La Habana Vieja","La Habana","Malecón, Capitolio y Prado","Coastal city","Golden hour",new Color(.2f,.25f,.29f),new Vector3(-70,0,-30),new Vector3(-35,0,-55),new Vector3(20,0,-52),new Vector3(68,0,-20),new Vector3(58,0,35),new Vector3(10,0,58),new Vector3(-48,0,42)),
   new CubanTrack("artemisa_soroa","Carretera de Soroa","Artemisa","Salto de Soroa y Sierra del Rosario","Mountain rainforest","Morning",new Color(.18f,.25f,.18f),new Vector3(-65,0,35),new Vector3(-50,3,-20),new Vector3(-10,8,-55),new Vector3(40,6,-35),new Vector3(65,1,20),new Vector3(20,0,55)),
   new CubanTrack("mayabeque_jibacoa","Costa de Jibacoa","Mayabeque","Playa Jibacoa","Tropical coast","Sunset",new Color(.22f,.29f,.28f),new Vector3(-65,0,-25),new Vector3(-20,0,-48),new Vector3(35,0,-42),new Vector3(65,0,5),new Vector3(35,0,48),new Vector3(-30,0,42)),
   new CubanTrack("matanzas_varadero","Varadero y la Península","Matanzas","Varadero y Cuevas de Bellamar","Beach resort","Bright day",new Color(.25f,.31f,.30f),new Vector3(-70,0,-20),new Vector3(-35,0,-50),new Vector3(25,0,-48),new Vector3(68,0,-10),new Vector3(50,0,42),new Vector3(-15,0,52),new Vector3(-65,0,20)),
   new CubanTrack("cienfuegos_bahia","Paseo del Prado y la Bahía","Cienfuegos","Punta Gorda y Palacio de Valle","Bay city","Sunset",new Color(.2f,.28f,.29f),new Vector3(-65,0,-30),new Vector3(-15,0,-52),new Vector3(42,0,-35),new Vector3(65,0,15),new Vector3(20,0,55),new Vector3(-45,0,38)),
   new CubanTrack("villa_clara_remedios","Parrandas de Remedios","Villa Clara","Plaza de Remedios","Colonial town","Night festival",new Color(.27f,.24f,.21f),new Vector3(-55,0,-30),new Vector3(-12,0,-48),new Vector3(48,0,-30),new Vector3(52,0,28),new Vector3(0,0,50),new Vector3(-50,0,22)),
   new CubanTrack("sancti_trinidad","Trinidad Patrimonio","Sancti Spíritus","Plaza Mayor y Valle de los Ingenios","Colonial hills","Golden hour",new Color(.29f,.25f,.2f),new Vector3(-60,0,-25),new Vector3(-30,2,-52),new Vector3(25,4,-45),new Vector3(60,1,-5),new Vector3(35,0,45),new Vector3(-30,0,50),new Vector3(-62,0,10)),
   new CubanTrack("ciego_cayos","Jardines del Rey","Ciego de Ávila","Cayo Coco y sus puentes","Island causeway","Bright day",new Color(.24f,.31f,.29f),new Vector3(-75,0,-12),new Vector3(-45,0,-42),new Vector3(15,0,-48),new Vector3(72,0,-18),new Vector3(58,0,30),new Vector3(-5,0,48),new Vector3(-70,0,22)),
   new CubanTrack("camaguey_plazas","Laberinto de Camagüey","Camagüey","Parque Agramonte y plazas","Historic city","Afternoon",new Color(.27f,.24f,.21f),new Vector3(-60,0,-38),new Vector3(-10,0,-50),new Vector3(15,0,-15),new Vector3(60,0,-35),new Vector3(55,0,35),new Vector3(5,0,50),new Vector3(-18,0,15),new Vector3(-62,0,35)),
   new CubanTrack("las_tunas_manati","Puerto de Manatí","Las Tunas","Costa norte tunera","Dry tropical coast","Morning",new Color(.28f,.28f,.22f),new Vector3(-65,0,-20),new Vector3(-25,0,-50),new Vector3(35,0,-42),new Vector3(65,0,8),new Vector3(25,0,48),new Vector3(-45,0,38)),
   new CubanTrack("holguin_guardalavaca","Guardalavaca y Loma de la Cruz","Holguín","Loma de la Cruz y Guardalavaca","Hills and beach","Sunrise",new Color(.22f,.28f,.2f),new Vector3(-60,0,35),new Vector3(-48,5,-20),new Vector3(-5,10,-52),new Vector3(48,5,-30),new Vector3(62,0,25),new Vector3(10,0,52)),
   new CubanTrack("granma_bayamo","Bayamo y Sierra Maestra","Granma","Centro histórico y ruta serrana","Mountain foothills","Golden hour",new Color(.24f,.25f,.18f),new Vector3(-65,0,-25),new Vector3(-20,0,-48),new Vector3(35,4,-40),new Vector3(65,8,0),new Vector3(28,3,48),new Vector3(-45,0,35)),
   new CubanTrack("santiago_morro","Santiago y El Morro","Santiago de Cuba","Castillo del Morro y bahía","Harbour hills","Night",new Color(.12f,.16f,.2f),new Vector3(-65,0,-25),new Vector3(-25,5,-50),new Vector3(35,7,-35),new Vector3(65,2,10),new Vector3(25,0,50),new Vector3(-48,2,35)),
   new CubanTrack("guantanamo_baracoa","La Farola hasta Baracoa","Guantánamo","Viaducto de La Farola y Yunque","Rainforest mountain","Cloudy",new Color(.16f,.23f,.18f),new Vector3(-65,0,30),new Vector3(-55,8,-25),new Vector3(-10,14,-55),new Vector3(42,9,-38),new Vector3(65,2,12),new Vector3(20,0,55)),
   new CubanTrack("pinar_vinales","Valle de Viñales","Pinar del Río","Mogotes y Mural de la Prehistoria","Karst valley","Morning mist",new Color(.2f,.27f,.18f),new Vector3(-65,0,28),new Vector3(-50,2,-25),new Vector3(-12,5,-55),new Vector3(42,4,-38),new Vector3(65,0,12),new Vector3(18,0,52)),
   new CubanTrack("isla_punta_frances","Punta Francés","Isla de la Juventud","Nueva Gerona y Punta Francés","Island forest coast","Sunset",new Color(.18f,.28f,.27f),new Vector3(-65,0,-25),new Vector3(-20,0,-50),new Vector3(40,0,-42),new Vector3(65,0,12),new Vector3(25,0,52),new Vector3(-45,0,35))
  };
 }
}

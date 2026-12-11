export type Vehicle = {
 id:string; name:string; kind:'CAR'|'BIKE'; color:string;
 speed:number; acceleration:number; handling:number; durability:number; level:number;
};
export type RaceResult = {position:number;score:number;reward:number;distance:number;duration:number;track?:string;difficulty?:string};
export const starterVehicles:Vehicle[]=[
 {id:'car-01',name:'YEMG PHANTOM',kind:'CAR',color:'#19E6C2',speed:68,acceleration:62,handling:70,durability:75,level:0},
 {id:'bike-01',name:'VOLT R1',kind:'BIKE',color:'#FFB547',speed:74,acceleration:78,handling:65,durability:54,level:0},
 {id:'car-02',name:'NIGHTFALL GT',kind:'CAR',color:'#9B8CFF',speed:78,acceleration:58,handling:61,durability:80,level:0}
];
export function upgradeVehicle(v:Vehicle):Vehicle{
 if(v.level>=5)return v;
 return {...v,level:v.level+1,speed:Math.min(100,v.speed+3),acceleration:Math.min(100,v.acceleration+3),handling:Math.min(100,v.handling+2),durability:Math.min(100,v.durability+2)};
}
export function simulateRace(v:Vehicle,skill:number,track='NEON CITY',difficulty='NORMAL'):RaceResult{
 const rating=v.speed*.34+v.acceleration*.28+v.handling*.25+v.durability*.13;
 const trackFactor=track==='DESERT RUN'?(v.durability*.06):track==='COASTLINE'?(v.handling*.07):(v.acceleration*.06);\n const difficultyFactor=difficulty==='PRO'?-12:difficulty==='ROOKIE'?10:0;\n const performance=rating+Math.max(0,Math.min(100,skill))*.18+trackFactor+difficultyFactor+Math.random()*18;
 const position=performance>91?1:performance>77?2:performance>62?3:4;
 return {position,score:Math.round(performance),reward:position===1?50:position===2?30:position===3?20:0,distance:3,duration:42+Math.floor(Math.random()*28),track,difficulty};
}

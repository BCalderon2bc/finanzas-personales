const kinds={card_due:'Pagos de tarjeta',card_cut:'Cortes',installment:'Cuotas',debt:'Deudas',receivable:'Cobros',service:'Servicios'};
export function upwardMoney(value,currency) {
 const match=String(value).match(/^(-?)(\d+)(?:\.(\d+))?$/);if(!match)return '';
 const fraction=match[3]||'';
 // Redondeo habitual de presentación; conserva los importes originales.
 let cents=BigInt(match[2])*100n+BigInt(fraction.padEnd(2,'0').slice(0,2));
 if(fraction.padEnd(3,'0')[2]>='5')cents++;
 const whole=(cents/100n).toString().replace(/\B(?=(\d{3})+(?!\d))/g,',');
 return `${cents===0n?'':match[1]}${currency==='USD'?'$':'C$'}${whole}.${String(cents%100n).padStart(2,'0')}`;
}
function day(value){if(!/^\d{4}-\d{2}-\d{2}$/.test(String(value)))return null;const date=new Date(`${value}T00:00:00Z`);return Number.isFinite(date.valueOf())&&date.toISOString().slice(0,10)===value?date.valueOf()/86400000:null;}
export function buildDigest(input,today,{hide=true}={}) {
 const reference=day(today);const seen=new Set();
 const rows=input.filter(row=>{
  const key=String(row.key||`${row.kind}:${row.entity_id}:${row.due_date}`);
  if(day(row.due_date)===null||seen.has(key))return false;seen.add(key);return true;
 }).sort((a,b)=>String(a.due_date).localeCompare(String(b.due_date))||String(a.key||'').localeCompare(String(b.key||'')));
 let overdue=0,due=0,upcoming=0;
 for(const row of rows){const delta=day(row.due_date)-reference;if(reference===null)upcoming++;else if(delta<0)overdue++;else if(delta===0)due++;else upcoming++;}
 if(!rows.length)return{title:'Mi Billete · Resumen diario',body:'No hay compromisos pendientes con tus filtros actuales.',total:0};
 const urgency=[ifCount(overdue,'vencidos'),ifCount(due,'para hoy'),ifCount(upcoming,'próximos')].filter(Boolean).join(' · ');
 const counts=Object.entries(kinds).map(([kind,label])=>{const count=rows.filter(row=>row.kind===kind).length;return count?`${label}: ${count}`:null;}).filter(Boolean).join(' · ');
 const lines=[urgency,counts];
 if(!hide){
  for(const row of rows.slice(0,3)){
   const [year,month,date]=row.due_date.split('-');
   const delta=day(row.due_date)-reference;
   const dateLabel=delta<0?'Venció':delta===0?'Hoy':'Vence';
   const name=Array.from(String(row.title||kinds[row.kind]||'Compromiso').replace(/\s+/g,' ').trim()).slice(0,64).join('');
   const amount=row.amount==null?'':` · ${upwardMoney(row.amount,row.currency)}`;
   lines.push(`${name}${amount} · ${dateLabel} ${date}/${month}/${year}`);
  }
  if(rows.length>3)lines.push(`+${rows.length-3} más. Abre para revisar.`);
 }else lines.push('Abre Mi Billete para ver conceptos, fechas y montos.');
 return{title:`Mi Billete · ${rows.length} ${rows.length===1?'pendiente':'pendientes'}`,body:lines.filter(Boolean).join('\n'),total:rows.length};
}
function ifCount(count,label){if(count===1&&label==='vencidos')label='vencido';if(count===1&&label==='próximos')label='próximo';return count?`${count} ${label}`:'';}

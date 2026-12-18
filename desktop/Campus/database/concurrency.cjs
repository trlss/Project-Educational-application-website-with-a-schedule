// Run only on a test database. Set PGHOST, PGPORT, PGDATABASE, PGUSER and PGPASSWORD.
const {Client}=require('pg')
const count=Number(process.argv[2]||200)
if(!Number.isInteger(count)||count<2||count>200)throw Error('2..200 clients')
const clients=Array.from({length:count},()=>new Client({connectionTimeoutMillis:30000}))
const db=clients[0]
async function main(){
 let ev
 try{
  for(let i=0;i<count;i+=10)await Promise.all(clients.slice(i,i+10).map(c=>c.connect()))
  const {rows}=await db.query("SELECT DISTINCT group_id,min(day) OVER () first FROM campus.live")
  const durations=await Promise.all(clients.map(async(c,i)=>{
   const {group_id,first}=rows[i%rows.length]
   const start=performance.now()
   const r=await c.query("SELECT lesson_id,subject,teacher,room,starts_at,ends_at FROM campus.live WHERE group_id=$1 AND day BETWEEN $2::date AND $2::date+6 ORDER BY day,starts_at",[group_id,first])
   if(![10,15].includes(r.rowCount))throw Error('unexpected week')
   return Math.round(performance.now()-start)
  }))
  durations.sort((a,b)=>a-b)
  console.log('PASS weekly reads',count,'p95 ms',durations[Math.ceil(count*.95)-1],'max ms',durations.at(-1))
  const students=(await db.query("SELECT user_id FROM campus.students ORDER BY student_number LIMIT 2")).rows
  ev=(await db.query(`INSERT INTO campus.events(title,type,department_id,organizer_id,starts_at,ends_at,capacity,description,outcomes,audience,status)
   SELECT 'Race test',type,department_id,organizer_id,now()+interval '1 day',now()+interval '25 hours',1,'test','{}','{}','scheduled' FROM campus.events LIMIT 1 RETURNING id`)).rows[0].id
  const result=await Promise.all(students.map(async(s,i)=>{
   try{await clients[i].query("SELECT * FROM campus.book($1,$2)",[ev,s.user_id]);return 'OK'}
   catch(e){if(e.code==='P0409')return e.code;throw e}
  }))
  if(result.sort().join()!=='OK,P0409')throw Error(result.join())
  console.log('PASS last seat',result)
 }finally{
  if(ev){
   await db.query("DELETE FROM campus.event_bookings WHERE event_id=$1",[ev])
   await db.query("DELETE FROM campus.events WHERE id=$1",[ev])
  }
  await Promise.allSettled(clients.map(c=>c.end()))
 }
}
main().catch(e=>{console.error(e.message);process.exitCode=1})

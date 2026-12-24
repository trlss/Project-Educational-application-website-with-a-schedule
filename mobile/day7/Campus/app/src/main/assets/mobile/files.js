const homeworkTypes='.7z,.zip,.png,.jpg,.jpeg,.pdf,.docx,.xlsx,.pptx,.txt';
function homeworkInput(){
  return '<label>Один файл до 100 МБ включительно<input type="file" name="file" accept="'+homeworkTypes+'" style="max-width:100%;min-width:0"></label>';
}
async function uploadHomework(file,valid,status){
  if(!file.size||file.size>104857600)throw Error('Выберите непустой файл до 100 МБ включительно.');
  if(file.name.length>255||!homeworkTypes.split(',').some(ext=>file.name.toLowerCase().endsWith(ext)))throw Error('Проверьте имя и формат файла. Допустимы '+homeworkTypes);
  const id=CampusWindows.beginFile(file.size);
  if(!id)throw Error('Не удалось подготовить загрузку. Проверьте свободное место и повторите попытку.');
  try{
    const step=196608;
    for(let i=0;i<file.size;i+=step){
      if(!valid())throw Error('Загрузка отменена');
      status.textContent='Подготовка файла · '+Math.floor(100*i/file.size)+'%';
      const data=await new Promise((ok,no)=>{
        const reader=new FileReader();
        reader.onload=()=>ok(reader.result.split(',')[1]);
        reader.onerror=reader.onabort=()=>no(Error('Не удалось прочитать файл.'));
        reader.readAsDataURL(file.slice(i,i+step));
      });
      if(!CampusWindows.appendFile(id,data))throw Error('Не удалось подготовить файл. Проверьте свободное место.');
    }
    if(!valid())throw Error('Загрузка отменена');
    status.textContent='Загружаем файл…';
    const key=await campusTransport('desktop/files','POST',{id,name:file.name});
    if(!/^[a-f0-9]{32}$/i.test(key))throw Error('Сервер не подтвердил загрузку файла.');
    return key;
  }finally{CampusWindows.discardFile(id)}
}

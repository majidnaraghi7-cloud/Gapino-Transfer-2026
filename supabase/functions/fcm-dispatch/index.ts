import { createClient } from "npm:@supabase/supabase-js@2.116.0";

const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
function pemBytes(pem: string): Uint8Array {
  const clean = pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  return Uint8Array.from(atob(clean), c => c.charCodeAt(0));
}
async function googleAccessToken(serviceAccount: Record<string,string>): Promise<string> {
  const now = Math.floor(Date.now()/1000);
  const header = base64Url(new TextEncoder().encode(JSON.stringify({alg:"RS256",typ:"JWT"})));
  const claim = base64Url(new TextEncoder().encode(JSON.stringify({
    iss:serviceAccount.client_email, sub:serviceAccount.client_email,
    aud:"https://oauth2.googleapis.com/token",
    scope:"https://www.googleapis.com/auth/firebase.messaging",
    iat:now, exp:now+3600
  })));
  const unsigned = header+"."+claim;
  const key = await crypto.subtle.importKey("pkcs8",pemBytes(serviceAccount.private_key),
    {name:"RSASSA-PKCS1-v1_5",hash:"SHA-256"},false,["sign"]);
  const signature = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5",key,new TextEncoder().encode(unsigned)));
  const assertion = unsigned+"."+base64Url(signature);
  const tokenResponse = await fetch("https://oauth2.googleapis.com/token",{
    method:"POST",headers:{"content-type":"application/x-www-form-urlencoded"},
    body:new URLSearchParams({grant_type:"urn:ietf:params:oauth:grant-type:jwt-bearer",assertion})
  });
  const tokenData = await tokenResponse.json().catch(()=>null);
  if(!tokenResponse.ok || typeof tokenData?.access_token!=="string") throw new Error("Google OAuth token exchange failed");
  return tokenData.access_token;
}

Deno.serve(async (req:Request)=>{
  if(req.method!=="POST") return json({error:"Method not allowed"},405);
  const workerSecret=Deno.env.get("GAPINO_PUSH_WORKER_SECRET");
  const provided=req.headers.get("x-gapino-worker-secret");
  if(!workerSecret || !provided || provided.length!==workerSecret.length ||
     !crypto.subtle.timingSafeEqual) {
    return json({error:"Worker is not configured"},503);
  }
  const encoder=new TextEncoder();
  const a=await crypto.subtle.digest("SHA-256",encoder.encode(provided));
  const b=await crypto.subtle.digest("SHA-256",encoder.encode(workerSecret));
  const equal=Array.from(new Uint8Array(a)).every((v,i)=>v===new Uint8Array(b)[i]);
  if(!equal) return json({error:"Unauthorized"},401);

  const supabaseUrl=Deno.env.get("SUPABASE_URL");
  const secret=Deno.env.get("SUPABASE_SECRET_KEYS");
  const legacy=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const serviceJson=Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
  if(!supabaseUrl || (!secret && !legacy) || !serviceJson) return json({error:"Push worker secrets are incomplete"},503);
  let serviceKey=legacy??"";
  if(secret){try{serviceKey=JSON.parse(secret).default??serviceKey;}catch{return json({error:"Supabase secret key configuration is invalid"},503);}}
  let account:Record<string,string>;
  try{account=JSON.parse(serviceJson);}catch{return json({error:"FCM service account JSON is invalid"},503);}
  if(!account.project_id || !account.client_email || !account.private_key) return json({error:"FCM service account fields are missing"},503);

  const admin=createClient(supabaseUrl,serviceKey,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:batch,error:claimError}=await admin.rpc("claim_gapino_push_outbox",{p_limit:25});
  if(claimError || !Array.isArray(batch)) return json({error:"Could not claim push notifications"},503);
  if(batch.length===0) return json({claimed:0,sent:0,failed:0});
  let accessToken:string;
  try{accessToken=await googleAccessToken(account);}catch{return json({claimed:batch.length,sent:0,failed:batch.length,error:"FCM authentication failed"},502);}

  let sent=0,failed=0;
  for(const item of batch){
    const tokens=Array.isArray(item.tokens)?item.tokens.filter((v):v is string=>typeof v==="string"):[];
    let delivered=0;
    for(const token of tokens){
      const response=await fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(account.project_id)}/messages:send`,{
        method:"POST",headers:{authorization:`Bearer ${accessToken}`,"content-type":"application/json"},
        body:JSON.stringify({message:{token,notification:{title:String(item.title??"گپینو"),body:String(item.body??"")},data:Object.fromEntries(Object.entries(item.data??{}).map(([k,v])=>[k,String(v)]))}})
      });
      if(response.ok) delivered++;
    }
    const ok=delivered>0;
    const {error}=await admin.rpc("finish_gapino_push_outbox",{p_outbox_id:item.outbox_id,p_success:ok,p_error:ok?null:(tokens.length?"FCM rejected all device tokens":"No active device tokens")});
    if(error || !ok) failed++; else sent++;
  }
  return json({claimed:batch.length,sent,failed});
});

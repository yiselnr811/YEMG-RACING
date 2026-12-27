using UnityEngine;
namespace TRIKE {
 [RequireComponent(typeof(Rigidbody))]
 public sealed class TrikeArcadeDriver:MonoBehaviour {
  public float acceleration=8f,maxSpeed=17f,turnRate=92f,lateralGrip=5f;Rigidbody body;float steer,throttle;
  void Awake(){body=GetComponent<Rigidbody>();body.constraints=RigidbodyConstraints.FreezeRotationX|RigidbodyConstraints.FreezeRotationZ;}
  void Update(){steer=Input.GetAxisRaw("Horizontal");throttle=Input.GetAxisRaw("Vertical");if(Input.touchCount>0){Vector2 p=Input.GetTouch(0).position;steer=Mathf.Clamp((p.x/Screen.width-.5f)*2,-1,1);throttle=p.y>Screen.height*.48f?1:0;}}
  void FixedUpdate(){Vector3 f=transform.forward;float speed=Vector3.Dot(body.velocity,f);if(throttle>0&&speed<maxSpeed)body.AddForce(f*acceleration,ForceMode.Acceleration);if(throttle<0)body.AddForce(-f*acceleration*.7f,ForceMode.Acceleration);float factor=Mathf.Clamp01(body.velocity.magnitude/3.5f);body.MoveRotation(body.rotation*Quaternion.Euler(0,steer*turnRate*factor*Time.fixedDeltaTime,0));Vector3 side=transform.right*Vector3.Dot(body.velocity,transform.right);body.AddForce(-side*lateralGrip,ForceMode.Acceleration);}
 }
}

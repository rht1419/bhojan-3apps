import { IsEnum, IsNotEmpty } from 'class-validator';

export enum PriorityAction {
  APPROVE = 'APPROVE',
  REJECT = 'REJECT',
}

export class PriorityRespondDto {
  @IsNotEmpty()
  @IsEnum(PriorityAction)
  action: PriorityAction;
}
